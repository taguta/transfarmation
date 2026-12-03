# Transfarmation: Delivery Plan

*2026-12-02. Turns the roadmap in `transfarmation_specifications.md` section 7 into work items. Status comes from the specification (v2.2) and `feature_audit_report.md`; where the code was not re-checked, that is said. Sizes are rough: **S** = under a day, **M** = a few days, **L** = a week or more. "Code" items need Flutter; "Non-code" items need people outside the codebase.*

## 1. Where we are

The farmer core is built and works offline: farm records, ledger and sale settlement, farmer statement, feasibility plan with PDF, loans and repayment tracking, crop diagnosis with expert escalation, and role-based desks for lenders, experts and admins. Consent, per-recipient data sharing and shared-device clean-up are in.

What is missing is mostly **access, trust and proof**: no USSD/SMS, no Shona or Ndebele text, no test on a real Android phone, sharing is recorded but not enforced on the server, and the legal and licensing gates have not been cleared. The Khula! review added a readiness and tenure track (G1 to G9), of which only the readiness rules exist as code.

## 2. Principles for ordering

1. **Verify before adding.** Nothing new ships on top of untested work.
2. **Pilot gates first.** P0 items and the legal gates (R1 to R4) outrank anything P1 or P2.
3. **Each item must work for the farmer alone** (the standalone-value test) before any lender or contractor view is built on it.
4. **No holding of funds.** Money flows wait for a licensed partner.

## 3. Work by stage

### Stage 0: Verify and ship what exists (this week)

| # | Item | Type | Size | Notes |
|---|---|---|---|---|
| 0.1 | Run `flutter test` and `flutter analyze`; fix failures, including `test/farmer_readiness_test.dart` (run 2026-12-02: 270 tests pass; analyzer reports info-level notes only) | Code | S | Blocks everything below |
| 0.2 | Commit the Khula-related docs and `FarmerReadiness` | Code | S | |
| 0.3 | Build and deploy web (`flutter build web --release`, `firebase deploy --only hosting`) | Code | S | Only worth doing once 0.1 passes and there is a visible change |
| 0.4 | Run the app on a real low-end Android phone and note start-up time on 3G | Code and field | M | Spec has this as untested; the pilot is Android first |

### Stage 1: Close the P0 gaps (before the 30 to 50 farmer pilot)

| # | Item | Spec ID | Type | Size | Depends on |
|---|---|---|---|---|---|
| 1.1 | Real levy rate in the ledger and plan (replace the 2% placeholder) | F2, F4 | Non-code then Code | S | Confirm the rate with the contractor or TIMB |
| 1.2 | Stress-test multi-day offline sync, including the known gap where rows show "synced" before the batch commits | A4 | Code | M | 0.4 |
| 1.3 | Field-agent onboarding fully offline with consent recorded | A2 | Code | M | |
| 1.4 | USSD/SMS fallback: view balance, confirm a delivery, receive alerts | A1 | Code and Non-code | L | Pick an aggregator or telco first; needs a server endpoint |
| 1.5 | Shona and Ndebele text for farmer-facing screens, reviewed by native speakers | A3 | Non-code then Code | M | Review file `docs/translations/shona_ndebele_review.csv` exists; wire more than the statement screen |
| 1.6 | Re-audit the other local repositories that read without a farmer filter | I6 | Code | M | |

### Stage 2: Readiness and tenure track (from the Khula! review)

| # | Item | ID | Type | Size | Depends on |
|---|---|---|---|---|---|
| 2.1 | Tenure field and optional document on the farm record: SQLite schema bump, sync payload, Firestore rule, migration test (Done except the document upload) | G2 | Code | M | 0.1 |
| 2.2 | Readiness screen on the farmer home, reading real records (Done) | G1 | Code | M | 2.1 |
| 2.3 | Ask the first pilot lender whether they want the checklist and which thresholds are acceptable | G1 | Non-code | S | A lender conversation |
| 2.4 | Show readiness in the Credit Desk, only for farmers who have shared it | G1, I4 | Code | M | 2.2, 3.1 |
| 2.5 | Record the onboarding channel and referrer per farmer | G9 | Code | S | |
| 2.6 | Field visit form (checklist, photos, GPS, notes), offline | G3 | Code | M | 1.3 |

### Stage 3: Trust and security

| # | Item | ID | Type | Size | Depends on |
|---|---|---|---|---|---|
| 3.1 | Enforce data sharing on the server: lender and contractor reads only through an active share | I4 | Code | L | Decide who counts as a recipient (open question) |
| 3.2 | Append-only audit log for loan decisions | Section 5 | Code | M | |
| 3.3 | Local encryption of the database and sync queue, after a spike on a low-end device | Section 12 | Code | L | 0.4 |
| 3.4 | Data deletion: define the staff process and the stated period | I5 | Non-code | S | R1 |
| 3.5 | Decide on server commands for money records and the Blaze plan | README | Non-code then Code | M | Budget decision |

### Stage 4: Money and market features (P1, once Stage 1 is done)

| # | Item | ID | Type | Size | Depends on |
|---|---|---|---|---|---|
| 4.1 | Test the loan-file PDF with a bank officer and revise | M2 | Non-code | S | A bank contact |
| 4.2 | Lender confirms repayments; add interest and fees to the schedule | M1 | Code | M | Lender rate stored on the loan |
| 4.3 | One application to several verified lenders, each showing its criteria | G5 | Code | M | 2.4 |
| 4.4 | Pre-harvest contractor offers feeding expected income into the statement | F5, G7 | Code | M | A pilot contractor |
| 4.5 | Contractor view of deliveries against contract and side-marketing flags | M5 | Code | M | 4.4 |
| 4.6 | Push notifications for weather and crop-stage alerts | F7 | Code | M | |
| 4.7 | Input credit through a licensed partner (vouchers, not cash) | M3 | Non-code then Code | L | Partner bank or PSP |

### Stage 5: Later (P2), not before the pilot gate

Compliance and certification tracker (G4), funder cohort view (G6), district-level content (G8), TIMB sync (M6), escrow and settlement waterfall (M4), freight matching, auction floor and marketplace. The IoT dashboard is already built and is not needed for the pilot.

## 4. Non-code gates (run in parallel from day one)

These decide whether real farmers can be onboarded, whatever the code state.

| Gate | Source | Needed before |
|---|---|---|
| POTRAZ data-controller licence and a data protection officer | R1 | First pilot farmers |
| Written position from TIMB on what data we receive and who owns it | R4 | Pilot start |
| Signed pilot contractor and a data-sharing agreement | R3 | Pilot start |
| Legal review of contracts, "escrow", "guaranteed" and "bankable" wording, and credit-licence need | R2, R6 | Any payment or contract feature |
| Every figure in sales or investor material has a source and date | R5 | External use |
| 15 to 20 field interviews, including one lender on readiness | Section 11 | Stage 2 design |

## 5. Suggested order of work

1. **Now:** 0.1 to 0.4.
2. **Next:** 2.1 and 2.2 in parallel with 1.1 and 1.3, while the non-code gates start.
3. **Then:** 1.2, 1.4, 1.5 and 2.3 to 2.6.
4. **Then:** Stage 3, with 3.1 before any lender sees readiness data.
5. **After the pilot gate:** Stage 4.

Stage 3.1 and the non-code gates are the likeliest to delay the pilot, so start the conversations early even though the code comes later.

## 6. Decisions needed from the product owner

- Which telco or aggregator for USSD/SMS (1.4).
- Whether to move to the Blaze plan and turn on server commands (3.5).
- Who counts as a data-share recipient: a bank branch, a company or an individual officer (3.1).
- The pilot contractor and the first lender to approach (2.3, 4.4).
- Who reviews Shona and Ndebele text (1.5).

## 7. How we will know it is on track

Use the metrics in specification section 8: activation (a farmer opens their statement twice in 30 days), weekly retention by onboarding channel, payout time, repayment against a matched group, cost per activated farmer, and the share of women and youth. Set baselines before the pilot starts.
