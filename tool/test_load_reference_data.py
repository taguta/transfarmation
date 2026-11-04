"""Tests for load_reference_data.py. Run: python tool/test_load_reference_data.py"""
import datetime as dt
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(__file__))
import load_reference_data as L  # noqa: E402

TODAY = dt.date(2026, 11, 4)


def good(**over):
    r = {
        'id': 'maize', 'commodity': 'Maize', 'category': 'grain', 'unit': 'per tonne',
        'price_usd': '432.00', 'previous_price_usd': '364.75', 'as_of': '2026-09-10',
        'basis': 'GMB producer price', 'source': 'GMB', 'source_url': 'https://example.com/x',
        'status': 'ready', 'note': '',
    }
    r.update(over)
    return r


class CheckRow(unittest.TestCase):
    def test_a_complete_row_passes(self):
        self.assertEqual(L.check_row(good(), TODAY), ([], []))

    def test_missing_source_is_refused(self):
        problems, _ = L.check_row(good(source='', source_url=''), TODAY)
        self.assertTrue(any('source is missing' in p for p in problems))
        self.assertTrue(any('source_url' in p for p in problems))

    def test_http_link_is_refused(self):
        problems, _ = L.check_row(good(source_url='http://example.com'), TODAY)
        self.assertTrue(any('https' in p for p in problems))

    def test_price_must_be_a_positive_number(self):
        for bad in ('', 'abc', '0', '-5', '2000000'):
            problems, _ = L.check_row(good(price_usd=bad), TODAY)
            self.assertTrue(problems, bad)

    def test_date_in_the_future_is_refused(self):
        problems, _ = L.check_row(good(as_of='2027-01-01'), TODAY)
        self.assertTrue(any('future' in p for p in problems))

    def test_bad_date_is_refused(self):
        problems, _ = L.check_row(good(as_of='10/09/2026'), TODAY)
        self.assertTrue(problems)

    def test_an_old_price_is_a_warning_not_an_error(self):
        problems, warnings = L.check_row(good(as_of='2024-01-01'), TODAY)
        self.assertEqual(problems, [])
        self.assertTrue(warnings)

    def test_unknown_category_and_status_are_refused(self):
        self.assertTrue(L.check_row(good(category='gold'), TODAY)[0])
        self.assertTrue(L.check_row(good(status='maybe'), TODAY)[0])

    def test_a_todo_row_with_no_price_is_fine(self):
        r = good(price_usd='', as_of='', source='', source_url='', basis='', status='todo')
        self.assertEqual(L.check_row(r, TODAY)[0], [])

    def test_ids_must_be_simple(self):
        self.assertTrue(L.check_row(good(id='Maize Price'), TODAY)[0])

    def test_previous_price_may_be_blank_but_not_zero(self):
        self.assertEqual(L.check_row(good(previous_price_usd=''), TODAY)[0], [])
        self.assertTrue(L.check_row(good(previous_price_usd='0'), TODAY)[0])


class Encode(unittest.TestCase):
    def test_fields_use_the_names_the_app_reads(self):
        f = L.encode(good(), '2026-11-04T00:00:00Z')['fields']
        self.assertEqual(f['commodityName']['stringValue'], 'Maize')
        self.assertEqual(f['price']['doubleValue'], 432.0)
        self.assertEqual(f['previousPrice']['doubleValue'], 364.75)
        self.assertEqual(f['asOf']['timestampValue'], '2026-09-10T00:00:00Z')
        self.assertEqual(f['sourceUrl']['stringValue'], 'https://example.com/x')

    def test_blank_previous_price_is_stored_as_zero(self):
        f = L.encode(good(previous_price_usd=''), 'x')['fields']
        self.assertEqual(f['previousPrice']['doubleValue'], 0.0)


class TheShippedFile(unittest.TestCase):
    def test_the_prices_file_has_no_problems(self):
        path = os.path.join(os.path.dirname(__file__), '..', 'docs', 'reference_data', 'commodity_prices.csv')
        rows = L.read_rows(path)
        ids = [r['id'] for r in rows]
        self.assertEqual(len(ids), len(set(ids)))
        for r in rows:
            problems, _ = L.check_row(r, TODAY)
            self.assertEqual(problems, [], r['id'])


if __name__ == '__main__':
    unittest.main()
