# What we took from Khula!

*2026-12-02. Sources: the "Khula! Toolkit" PDF (undated, one-page impact report, text extracted to `Khula Toolkit.txt`) and the public Khula! South Africa website (https://www.khula.co.za/), read on 2026-12-02. The Zimbabwe site khula.co.zw could not be loaded. Khula! is a South African agri-tech company, mostly fresh produce, so treat everything here as an idea to test, not proof.*

## What Khula! is

A South African platform with three product lines: an inputs marketplace, a trader app where farmers lock in buyers through pre-harvest crop contracts, and a money app where one production-finance application reaches several funding partners. Buyers and partners (funders, commodity groups, suppliers) use a web dashboard and farmer management tools.

## What the toolkit says

An impact report on a Market and Funding Readiness Programme run in cohorts from 2023 to 2025:

- 101 farmers recruited, 60 retained. About R35.7M in finance facilitated and 60 jobs created or renewed, as reported by Khula!.
- A "Four Pillars" approach: market readiness, funding readiness, market access, funding access. Farmers get a compliance specialist, agronomists and a relationship manager.
- Case studies of three farmers who got Global GAP certification support, then input finance, then an offtake agreement or retailer supply.
- Templates: business plan, financial projections, Global GAP v6 checklist, farm visit form.

Lessons the report records, and what each means for us:

| Khula! lesson | What we did with it |
|---|---|
| Land tenure insecurity was the biggest cause of drop-out | G2: record tenure and optional evidence; readiness check G1 |
| Financial training before funding gave better loan performance | G1: readiness checklist beside the loan application |
| Record-keeping needs ongoing support, not one training | Already our ledger and statement; G3 field visits for follow-up |
| Certification is a journey needing ongoing records | G4: compliance and certification tracker |
| Managing several co-funders is complex | G6: funder cohort view with shared definitions |
| Job creation is hard to measure without definitions | G6: agree definitions before reporting |
| Early results did not predict long-term success | Keep season-over-season history; do not judge after one season |
| Standard advice needed local adaptation | G8: district-level content |
| Mentors and referrals brought farmers in | G9: record the onboarding channel and referrals |

From the website: one application to several funders (G5) and pre-harvest crop contracts (G7).

## What we built now

`lib/features/farm/domain/farmer_readiness.dart` and `test/farmer_readiness_test.dart`: the `LandTenure` enum, the readiness checklist rules and a helper that counts active ledger weeks. It is plain Dart with no database or screen. The tests pass (run 2026-12-02 as part of the full suite).

## What we deliberately did not copy

- **A product catalogue** of thousands of items. Start with a few tobacco and tomato inputs.
- **BBBEE sourcing.** It is a South African scheme. Zimbabwe's equivalent, if buyers want one, still needs research.
- **Staff-heavy support** (a relationship manager per farmer). Use our Advisory Desk experts and field agents instead.
- **Khula!'s numbers as evidence.** Rule R5 requires a source and date on every figure in our own material, and these come from a different country, crop mix and programme.

## Next steps, in order

1. Add a tenure field and optional document to the farm record (needs a SQLite schema bump, a sync payload and a Firestore rule, plus a migration test).
2. Build the readiness screen on the farmer home, reading the checklist from real records.
3. Show the checklist in the Credit Desk, only for farmers who have shared it (I4).
4. Ask the first pilot lender whether they want it, and which thresholds make sense.
5. Field visit form (G3) once the agent onboarding flow is reviewed.
