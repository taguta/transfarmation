#!/usr/bin/env python3
"""Check a reference-data CSV and load it into Firestore.

Run it from the project folder. By default it only CHECKS the file and shows
what it would write. Add --apply to write.

    python tool/load_reference_data.py docs/reference_data/commodity_prices.csv
    python tool/load_reference_data.py docs/reference_data/commodity_prices.csv --apply

It uses your own Google Cloud sign-in (`gcloud auth login`), so you must be an
owner or editor of the Firebase project. It never deletes anything.

A row is loaded only when it has status `ready`. Rows marked `needs_check` or
`todo` are listed but skipped, unless you pass --include-needs-check for the
first of those.
"""
import argparse
import csv
import datetime as dt
import json
import re
import subprocess
import sys
import urllib.error
import urllib.request

PROJECT_DEFAULT = 'tinostaguta'
CATEGORIES = {'grain', 'oilseed', 'cash_crop', 'legume', 'vegetable', 'fruit', 'livestock'}
STATUSES = {'ready', 'needs_check', 'todo'}
MAX_AGE_DAYS = 400
MAX_PRICE = 1_000_000


def fail(msg):
    print('ERROR:', msg)
    sys.exit(1)


def read_rows(path):
    with open(path, newline='', encoding='utf-8-sig') as f:
        return list(csv.DictReader(f))


def check_row(r, today):
    """Return (problems, warnings) for one CSV row."""
    problems, warnings = [], []
    status = (r.get('status') or '').strip()
    if status not in STATUSES:
        problems.append(f"status must be one of {sorted(STATUSES)}")
        return problems, warnings
    if not re.fullmatch(r'[a-z0-9][a-z0-9-]*', (r.get('id') or '').strip()):
        problems.append('id must be lowercase letters, numbers and dashes')
    if status == 'todo':
        return problems, warnings  # an empty row waiting for a price
    if not (r.get('commodity') or '').strip():
        problems.append('commodity name is missing')
    if (r.get('category') or '').strip() not in CATEGORIES:
        problems.append(f"category must be one of {sorted(CATEGORIES)}")
    if not (r.get('unit') or '').strip():
        problems.append('unit is missing')
    try:
        price = float(r.get('price_usd', ''))
        if not 0 < price <= MAX_PRICE:
            problems.append('price_usd must be above 0')
    except ValueError:
        problems.append('price_usd is not a number')
    prev = (r.get('previous_price_usd') or '').strip()
    if prev:
        try:
            if float(prev) <= 0:
                problems.append('previous_price_usd must be above 0 when given')
        except ValueError:
            problems.append('previous_price_usd is not a number')
    try:
        as_of = dt.date.fromisoformat((r.get('as_of') or '').strip())
        if as_of > today:
            problems.append('as_of is in the future')
        elif (today - as_of).days > MAX_AGE_DAYS:
            warnings.append(f'as_of is {(today - as_of).days} days old')
    except ValueError:
        problems.append('as_of must be a date like 2026-11-04')
    if not (r.get('source') or '').strip():
        problems.append('source is missing: every price must say where it came from')
    if not (r.get('source_url') or '').strip().startswith('https://'):
        problems.append('source_url must be an https link')
    if not (r.get('basis') or '').strip():
        problems.append('basis is missing: say what kind of price this is')
    return problems, warnings


def token():
    try:
        return subprocess.check_output('gcloud auth print-access-token', shell=True).decode().strip()
    except Exception:
        fail('Could not get a Google sign-in. Run `gcloud auth login` first.')


def encode(r, now):
    def s(v): return {'stringValue': v}
    fields = {
        'commodityName': s(r['commodity'].strip()),
        'category': s(r['category'].strip()),
        'unit': s(r['unit'].strip()),
        'price': {'doubleValue': float(r['price_usd'])},
        'asOf': {'timestampValue': r['as_of'].strip() + 'T00:00:00Z'},
        'basis': s(r['basis'].strip()),
        'source': s(r['source'].strip()),
        'sourceUrl': s(r['source_url'].strip()),
        'updatedAt': {'timestampValue': now},
    }
    prev = (r.get('previous_price_usd') or '').strip()
    fields['previousPrice'] = {'doubleValue': float(prev) if prev else 0.0}
    if (r.get('note') or '').strip():
        fields['note'] = s(r['note'].strip())
    return {'fields': fields}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('csv_path')
    ap.add_argument('--apply', action='store_true', help='write to Firestore (default is a check only)')
    ap.add_argument('--include-needs-check', action='store_true', help='also load rows marked needs_check')
    ap.add_argument('--project', default=PROJECT_DEFAULT)
    args = ap.parse_args()

    today = dt.date.today()
    rows = read_rows(args.csv_path)
    if not rows:
        fail('the file has no rows')

    ids = [(r.get('id') or '').strip() for r in rows]
    dupes = {i for i in ids if ids.count(i) > 1}
    if dupes:
        fail(f'duplicate ids: {sorted(dupes)}')

    to_load, skipped, bad = [], [], []
    for n, r in enumerate(rows, 2):  # line 1 is the header
        problems, warnings = check_row(r, today)
        status = (r.get('status') or '').strip()
        label = f"line {n}: {r.get('id', '?')}"
        if problems:
            bad.append((label, problems))
        elif status == 'ready' or (status == 'needs_check' and args.include_needs_check):
            to_load.append(r)
            for w in warnings:
                print(f'warning  {label}: {w}')
        else:
            skipped.append((label, status))

    print(f"\nFile: {args.csv_path}   Project: {args.project}   Today: {today}")
    print(f"  ready to load : {len(to_load)}")
    print(f"  skipped       : {len(skipped)} ({', '.join(sorted({s for _, s in skipped})) or 'none'})")
    print(f"  with problems : {len(bad)}")
    for label, problems in bad:
        for p in problems:
            print(f'  PROBLEM {label}: {p}')
    if bad:
        fail('fix the problems above, then run again. Nothing was written.')

    print('\nWould write:')
    for r in to_load:
        print(f"  {r['id']:<28} {r['commodity']:<36} {r['unit']:<14} {float(r['price_usd']):>9.2f}   as of {r['as_of']}")
    if not args.apply:
        print('\nCheck only. Nothing was written. Add --apply to load these.')
        return

    tok = token()
    now = dt.datetime.now(dt.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')
    base = f'https://firestore.googleapis.com/v1/projects/{args.project}/databases/(default)/documents/commodity_prices'
    headers = {'Authorization': f'Bearer {tok}', 'x-goog-user-project': args.project, 'Content-Type': 'application/json'}
    done = 0
    for r in to_load:
        req = urllib.request.Request(f"{base}/{r['id'].strip()}", method='PATCH',
                                     data=json.dumps(encode(r, now)).encode(), headers=headers)
        try:
            urllib.request.urlopen(req)
            done += 1
        except urllib.error.HTTPError as e:
            fail(f"writing {r['id']} failed ({e.code}): {e.read()[:200].decode()}")
    print(f'\nLoaded {done} prices into {args.project}.')


if __name__ == '__main__':
    main()
