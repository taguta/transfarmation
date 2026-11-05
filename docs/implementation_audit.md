# Transfarmation: Module and Feature Implementation Audit

*Date: 2026-11-04. Scope: every module and feature in the Principal's brief (`docs/modules_and_features.md`, 113 features) checked against `lib/` at commit `edbed22`, plus the live Firestore project. Written for the founders and the product team.*

## 1. Verdict

Of the **113 proposed features**, **5 (4%) are built**, **31 (27%) are partial**, **0 are simulated**, and **77 (68%) are not built**. This is the position **after the fixes of 2026-11-04** (section 9). Before them, one feature was simulated and the batch QR counted as partial.

The farmer's standalone core is genuinely there and tested: feasibility plan, ledger and statement, loans and repayments, offline sync, consent and data-sharing. Almost everything that involves **another party** (regulators, banks, transporters, auction floors, agents, retailers) is not built, which is consistent with the plan's later phases.

The first pass of this audit found **things that misled a farmer** (a simulated expert chat, an invented farm map, a false escrow claim, a counter-offers promise, a dead QR, hard-coded weather figures). **All of them were removed or corrected on 2026-11-04** and a test now fails the build if any returns.

**What is still true:** the live backend is empty. Prices, weather, contracts, group orders, experts, savings groups, marketplace products and service partners all have 0 documents. There are no admins, no verified lenders and no verified experts, so loans cannot be decided, escalations cannot be answered and savings groups cannot be created. No Cloud Function is deployed. A real user sees empty screens until the reference data and the three roles exist. These need decisions and data from the owners, not code.

## 2. Scorecard by module

| # | Module | Phase | Built | Partial | Simulated | Not built |
|---|---|---|---|---|---|---|
| 1 | Bankable Feasibility & Offtake Agreements | Phase 1 | 1 | 3 | 0 | 3 |
| 2 | Agronomy: Snap & Solve Diagnostics | Phase 1 | 0 | 6 | 0 | 1 |
| 3 | Accounting & Digital Ledger / Input Escrow | Phase 1 | 1 | 2 | 0 | 5 |
| 4 | TIMB Biometric Registry Sync | Phase 2 | 0 | 0 | 0 | 3 |
| 5 | Statutory Levy & Environmental Compliance | Phase 2 | 0 | 1 | 0 | 3 |
| 6 | Horticulture Expansion (Tomatoes) | Cross-phase | 0 | 3 | 0 | 3 |
| 7 | Freight Matching & Escrow Settlement | Phase 3 | 0 | 0 | 0 | 8 |
| 8 | Refrigeration & Storage | Phase 3 | 0 | 1 | 0 | 4 |
| 9 | Consumer, Retailer & Offtaker Integration | Phase 4 | 0 | 1 | 0 | 8 |
| 10 | Tobacco Auction Floors & Commodity Exchange | Phase 4 | 0 | 0 | 0 | 7 |
| 11 | Marketing & CRM | Phase 4 | 0 | 0 | 0 | 4 |
| 12 | Ecommerce Marketplace | Phase 4 | 0 | 3 | 0 | 2 |
| 13 | Advisor Desk | Cross-cutting | 1 | 2 | 0 | 2 |
| 14 | Agent Console | Cross-cutting | 0 | 0 | 0 | 5 |
| 15 | Service Provider Portal | Cross-cutting | 0 | 0 | 0 | 5 |
| 16 | Government & Policy Insights | Cross-cutting | 0 | 1 | 0 | 4 |
| C1 | Role-Based Workspace Engine | Cross-cutting | 1 | 2 | 0 | 2 |
| C2 | Multi-Role Identity & Integrity | Cross-cutting | 0 | 1 | 0 | 3 |
| C3 | Unified Master Dashboard UX | Cross-cutting | 1 | 5 | 0 | 1 |
| C4 | Pilot Programme: Cluster-Zero | Cross-cutting | 0 | 0 | 0 | 4 |
| | **Total (113)** | | **5** | **31** | **0** | **77** |

**Definitions.** *Built*: works end to end in the app (it may still need backend data or a deployed function; see section 5). *Partial*: some of the feature exists. *Simulated*: the screen appears to work but does not do what it shows. *Not built*: no meaningful code.

## 3. Feature-by-feature evidence

### 1. Bankable Feasibility & Offtake Agreements (Phase 1)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Digital farm profiling: drop a GPS pin; auto-detect soil type, local rainfall history and acreage | **Partial** | Farm profile (name, size, agro-ecological region, water, soil) now captures a real GPS point through 'Use my location'. Field boundaries can now be recorded (see below). No rainfall or soil auto-detection. |
| Automated bankable feasibility generator: 24-month cash flow, input requirement schedule and yield model, in minutes and offline | **Built** | `feasibility_calculator.dart`: Tobacco and Tomatoes templates, 24-month cash flow, debt-service cover, break-even, warnings, chart and lender PDF; 3 test files. Inputs appear as cost per hectare, not a dated input schedule. |
| Pre-vetted digital offtake agreements and bankable project templates that skip long loan application steps | **Partial** | Contract opportunities list with an apply action. No pre-vetted templates. Live Firestore holds 0 contracts, so the screen is empty. |
| Smart offtake matcher: standard contract templates from licensed contractors (minimum input packages, grading standards) | **Not built** | No clause templates or matching. A contract is a list of requirements and what the buyer provides. |
| Every contract clause shown in plain Shona and Ndebele | **Not built** | The translation mechanism covers only the statement screen. Shona and Ndebele drafts are unreviewed, so both languages show as unavailable. |
| Instant digital sign-off with a cryptographically secured contract | **Not built** | Apply only. No signature, no signed document. |
| Live credit-scoring ledger built from real input use, so banks can lend to the smallest grower | **Partial** | `credit_scoring.dart`: rule-based indicative score from farm size, crop, farming type and repayment history, shown in the Credit Desk. Input usage is not scored, and a bank cannot read the farmer's ledger (sharing is recorded, not enforced). |

### 2. Agronomy: Snap & Solve Diagnostics (Phase 1)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| GPS field mapping and auto-boundary set-up | **Partial** | FIXED: the invented map is removed and fields are listed. A single farm GPS point is captured, and a field's boundary can be walked and recorded corner by corner. The area is an approximation (it drifts near borders and for large fields), and the boundary is checked for crossing edges. Unit tested; the recording screen was not fully exercised in a browser. |
| Hyper-local weather and satellite feed: frost, storm and dry-spell alerts, irrigation scheduling | **Partial** | FIXED: weather now follows the farm's saved location (nearest province), and shows a prompt when there is none. Data still comes from Open-Meteo through a scheduled Cloud Function that is not deployed; live `weather_alerts` and `weather_forecasts` hold 0 documents. No satellite feed. Hard-coded '145 GDD' and '80% Risk' tiles were also removed. |
| Offline pest and disease detection from a photo, with severity rating, exact local remedy and where to buy the input | **Partial** | Symptom checker with an evidence-scaled confidence cap, severity and remedy from the knowledge base, plus human escalation. No image recognition: the photo is only an attachment for the human. No 'where to buy'. |
| Crop-specific growth calendars (tobacco: seedbed, topping, priming, curing, grading; tomatoes: transplanting to harvest) | **Partial** | FIXED in part: the calendar now has tobacco with 6 stages (seedbed, transplanting, topping, reaping, grading, curing and sale) and tomatoes with 4, besides maize, soya, cattle and poultry. The new entries are drafts for an agronomist to review. Each field can now carry a planting date and shows "Now/Next" stage with dates; reminders follow the planting date. The stage timings are still drafts. |
| Timed action prompts by push notification or SMS (basal fertiliser, top dressing, curing preparation) | **Partial** | `ProactiveAlerts` turns weather warnings and the calendar into in-app notifications. No client push and no SMS. |
| A recommended chemical or fertiliser creates a draft ledger expense and signals the input escrow | **Not built** | No link from advice to the ledger or to escrow. |
| Crop log kept as an unalterable good-agricultural-practice audit trail for TIMB and export markets | **Partial** | Farm records keep fields, expenses and livestock, and cloud ledger lines are voided, not deleted. Not an unalterable good-practice log: local deletes are possible. |

### 3. Accounting & Digital Ledger / Input Escrow (Phase 1)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Zero-typing expense tracking: a photo of a receipt is read (OCR) and filed in the right category | **Not built** | No OCR package or code. |
| Voice-note logging in Shona, Ndebele and English | **Not built** | No speech or voice code. The onboarding screen says a voice guide is coming soon. |
| Ring-fenced input loans held in an input escrow account, not paid as cash | **Not built** | No escrow exists. The word appears only in a label on the group-buying screen. |
| Milestone-based release of inputs or vouchers, unlocked when the agronomy stage is confirmed | **Not built** | No escrow, so nothing to release. |
| Live cost-versus-revenue profitability dashboard | **Built** | Farmer statement, ledger totals and home tiles, with tests (`farmer_statement_test`, `sale_settlement_test`). |
| Automatic waterfall at sale: loan repayment, then statutory levies, then net profit to the farmer's wallet | **Partial** | `SaleSettlement` shows gross, levy %, loan deduction and net as ledger lines, but the farmer types the figures. Nothing is routed to a bank or regulator. |
| Unalterable digital financial history, so banks need no physical verification | **Partial** | Cloud ledger lines are append-only when server commands are on. `kServerCommands` is `false` today, so Firestore rules are the only check, and local entries can be deleted. Not cryptographically unalterable. |
| Instant credit scoring after about three seasons of clean data, without title deeds | **Not built** | The credit score is indicative and uses no season history. |

### 4. TIMB Biometric Registry Sync (Phase 2)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Sync with TIMB's Biometric Grower Registration System: digital ID, thumbprint hash and farm GPS bound to the profile | **Not built** | No TIMB or biometric code. 'TIMB' appears only in explanatory text. |
| Side-marketing prevention: when a bale is logged for transport or delivery, grower number and GPS origin are cross-checked and unauthorised sales flagged | **Not built** | No bale logging, grower number or GPS origin check. |
| End of manual registration queues | **Not built** | No registration flow. |

### 5. Statutory Levy & Environmental Compliance (Phase 2)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Automatic levy and reforestation-fee deductions at the point of sale | **Partial** | The sale screen has a levy % field pre-filled from the crop template. It is not deducted automatically or remitted. |
| Compliance certificates issued automatically | **Not built** | No certificates. |
| Real-time logging of curing fuel: sustainable coal, approved eucalyptus woodlots (for example Sustainable Afforestation Association) or indigenous timber | **Not built** | The ledger has a 'Fuel & curing' expense category only. No fuel-source logging. |
| Immediate compliance clearances needed for export permits | **Not built** | No clearances. |

### 6. Horticulture Expansion (Tomatoes) (Cross-phase)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Same architecture reused by configuration, not rebuilt | **Partial** | Tomatoes have a feasibility template, a calendar (draft) and knowledge-base entries. No horticulture-specific flows. |
| Cold-chain and cold-room telemetry replace curing-barn tracking | **Not built** | The IoT screen is generic; Bluetooth pairing is not built and the telemetry function was removed. |
| Spot-market aggregator replaces the auction floor (Mbare Musika, regional hubs) | **Not built** | No spot-market features. |
| Staggered planting planner to avoid gluts | **Not built** | No planting planner. |
| Daily price signals | **Partial** | Market prices screen exists, but live `commodity_prices` holds 0 documents and forecasts are labelled 'coming soon'. |
| One-tap harvest listing | **Partial** | The marketplace sell flow publishes a listing. It is not a one-tap listing from a harvest. |

### 7. Freight Matching & Escrow Settlement (Phase 3)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Load logging: weight, destination and pickup GPS pin | **Not built** | No freight code anywhere in `lib`. |
| Dispatch matching, 'Uber for agriculture': first-mile (carts, tractors), middle and long-mile (2-tonne trucks, kombis, haulage rigs) | **Not built** | No freight code anywhere in `lib`. |
| Freight fee locked in escrow when the job is accepted | **Not built** | No freight code anywhere in `lib`. |
| QR proof of delivery: driver scans at loading, receiver scans at drop-off | **Not built** | No freight code anywhere in `lib`. |
| Instant release of escrow to the transporter's mobile wallet or bank on confirmed delivery | **Not built** | No freight code anywhere in `lib`. |
| Backhaul optimisation: notify drivers of crop pickups near their drop-off point | **Not built** | No freight code anywhere in `lib`. |
| Transport costs logged automatically in the farmer's ledger | **Not built** | No freight code anywhere in `lib`. |
| Transport records verified against the grower's registered quota (for TIMB) | **Not built** | No freight code anywhere in `lib`. |

### 8. Refrigeration & Storage (Phase 3)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Booking of cold rooms and curing barns | **Not built** | No booking. |
| Shelf-life timers | **Not built** | No shelf-life timers. |
| Temperature and humidity telemetry | **Partial** | IoT sensor dashboard reads sensors from Firestore. Pairing is not built, there is no telemetry pipeline, and live holds 0 sensors. |
| Temperature-breach alerts | **Not built** | The breach-alert function was removed. |
| Proof that storage conditions were kept | **Not built** | No condition records. |

### 9. Consumer, Retailer & Offtaker Integration (Phase 4)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Virtual commodity exchange: buyers post forecast demand (volume, dates, grade) | **Not built** | No exchange. |
| Algorithmic aggregation of farming clusters to meet that demand months before harvest | **Not built** | No aggregation. |
| Forward contracts and upstream procurement automation | **Partial** | Contract opportunities with deadlines and buyer-provided inputs. No forward-contract automation, and live holds 0 contracts. |
| Standardised digital grading logs and a quality lock agreed before dispatch | **Not built** | Quality is a free-text field on a traceability batch. No grading log or quality lock. |
| Cold-chain integrity dashboards for retailers | **Not built** | No cold-chain dashboard. |
| Scan-to-origin QR traceability for consumers | **Not built** | FIXED by removal: the QR code pointed to a page that does not exist, so it was taken out. Each batch shows its code. A public verify page is not built. |
| Direct-to-consumer bulk marketplace for consumer co-ops and urban buyers | **Not built** | Group buying is for inputs, not produce. No consumer marketplace. |
| Automated procurement and inventory sync for retailers | **Not built** | No retailer features. |
| Escrow-backed payment on acceptance | **Not built** | No escrow. |

### 10. Tobacco Auction Floors & Commodity Exchange (Phase 4)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Digital bale tagging with tamper-proof QR or RFID tied to the grower's TIMB profile | **Not built** | No auction code. |
| Virtual arrival slots so trucks do not queue | **Not built** | No auction code. |
| Fast-track intake scanning of weight, moisture and preliminary grade | **Not built** | No auction code. |
| Hybrid bidding: electronic bids alongside floor bidding | **Not built** | No auction code. |
| Real-time grade arbitration logged by an AGRITEX or TIMB inspector | **Not built** | No auction code. |
| Within-the-hour settlement waterfall: loan repayment, levies, transport escrow, net proceeds to wallet | **Not built** | No auction code. |
| Digital spot market for tomatoes and grain with dynamic price boards and instant lot clearing | **Not built** | No auction code. |

### 11. Marketing & CRM (Phase 4)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Offline contact book of buyers and enquiries | **Not built** | No contact book. |
| Deal pipeline | **Not built** | No deal pipeline. |
| Shareable produce profile with ratings and delivery record | **Not built** | Ratings exist only for experts. |
| Direct connection to auction floors and processors, removing unnecessary agent layers | **Not built** | No direct connection. |

### 12. Ecommerce Marketplace (Phase 4)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Verified-seller catalogue and offer comparison (including counterfeit-seed protection) | **Partial** | Marketplace and input marketplace list products by category. No seller verification or offer comparison. |
| Escrow voucher redemption | **Not built** | No vouchers or escrow. |
| Equipment-as-a-service booking | **Not built** | No equipment booking. |
| Group buying of inputs | **Partial** | Group-buying screens are built. FIXED: the false 'Smart Escrow' line, the fixed threshold marker and the invented saving range are removed, and the discount shown is the real one. Group totals still depend on a Cloud Function that is not deployed, and live holds 0 group orders. |
| Produce listings and buyer offers | **Partial** | Listings publish to `marketplace_products`. FIXED: the sell screen no longer promises counter-offers. BUILT: a buyer can make one offer per listing; the seller accepts or declines; the buyer can withdraw. Works offline and is queued. Accepting only records the agreed price (no payment, no escrow). The Firestore rules for offers are written and pass the emulator tests but are NOT yet deployed, so offers do not sync live. |

### 13. Advisor Desk (Cross-cutting)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Crop-stress caseload dashboard to monitor many farms remotely (sensor and satellite feeds) | **Partial** | The Advisory Desk lists open cases with symptoms and matches. No sensor or satellite feeds and no multi-farm monitoring. |
| Escalation queue for diagnoses needing a human | **Built** | Escalation queue and reply (`advisory_desk_screen`, expert application). It needs a `verified_experts` record, and live holds 0, so nobody can answer today. |
| Advisory session scheduling | **Not built** | No booking or scheduling screen. The bookings table is never written. |
| Paid advice marketplace: farmers book advisory slots or buy custom fertiliser and chemical schedules | **Partial** | The experts list shows ratings and consultation fees. No payment or paid marketplace, and live holds 0 experts. |
| Practice management and reporting | **Not built** | No practice-management features. |

### 14. Agent Console (Cross-cutting)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Verified broker portal: agents act as local aggregators or extension officers on commission | **Not built** | No agent code. |
| Client roster and cluster performance metrics | **Not built** | No agent code. |
| Automatic commission engine paid through escrow | **Not built** | No agent code. |
| Digital receipts and aggregation logs | **Not built** | No agent code. |
| Ghost-farmer fraud detection | **Not built** | No agent code. |

### 15. Service Provider Portal (Cross-cutting)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Equipment-as-a-Service hub: booking of tractor hours and curing barns backed by escrow | **Not built** | The 'Services' list is the app's own shortcuts presented as partners, with invented names in a fallback list. |
| Regional input-demand insights and heatmaps, so stock is positioned where needed | **Not built** | No demand insights. |
| Inventory positioning data | **Not built** | No inventory data. |
| Disbursement logs | **Not built** | No disbursement logs. |
| Escrow-backed payment on service delivery | **Not built** | No escrow payments. |

### 16. Government & Policy Insights (Cross-cutting)

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| National macro-intelligence dashboard: crop progress, estimated tobacco volumes, food-security indicators | **Not built** | No national dashboard. |
| Early-warning maps for drought and pest outbreaks | **Not built** | Weather alerts are per region; no map or pest early-warning. |
| Transparent digital input vouchers (Pfumvudza, Intwasa) that remove leakage and ghost beneficiaries | **Partial** | Subsidy tracking lets a farmer record a subsidy application. No vouchers and no ministry side. |
| Regulator reports: levy tallies, compliance logs | **Not built** | No regulator reports. |
| Privacy-safe aggregation: no personal records exposed | **Not built** | No aggregation layer. |

### Cross-cutting capabilities

#### C1. Role-Based Workspace Engine

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| One identity, many roles, switch without signing out | **Built** | Workspace switcher with roles stored on the device. |
| Workspaces for 12+ participant types: farmers, advisors, consumers, contract intermediaries, bankers, service providers, government, regulators, manufacturers, auction floors, agents, transporters | **Partial** | Four workspaces (Farmer, Lender, Buyer, Expert) of the 12 or more asked. |
| Role-based access: each participant sees only what their function needs | **Partial** | Firestore rules enforce owner, verified lender, expert and admin. But the UI lets any user add any workspace locally, and lender and expert access depends on records that live does not have. |
| Event chain across workspaces (pickup, escrow lock, quota check, loan deduction, credit-score update) | **Not built** | No cross-workspace event chain. |
| Operational, tactical and strategic live reports instead of static PDFs | **Not built** | No live reports beyond the statement and tiles. |

#### C2. Multi-Role Identity & Integrity

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Single sign-on with national ID or TIMB grower number | **Partial** | Email, Google and phone sign-in. No national ID or TIMB grower number. |
| Shared wallet across roles (transport earnings pay the farm's input loan) | **Not built** | No wallet. |
| No self sign-off of proof of delivery: an independent receiver must confirm | **Not built** | No proof-of-delivery. |
| Audit trail of who grew, hauled and sold what, by biometric ID | **Not built** | No biometric audit trail. |

#### C3. Unified Master Dashboard UX

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| Role lens switcher and a global metric mirror (finance, escrows, alerts, weather and market indices) | **Partial** | Role switcher and home tiles (cash in, cash out, owed). No escrows, weather or market ticker. |
| Farmer hero card with the next action; quick-action dial (Snap & Solve, Book Transport, My Ledger) | **Partial** | A 'Today' card and quick actions exist. No 'Book Transport'. |
| Transporter freight radar and one-tap proof of delivery | **Not built** | No transporter workspace. |
| Banker and contractor risk heatmap and live waterfall dashboard | **Partial** | The Credit Desk lists applications with indicative scores. No heatmap or waterfall. |
| Offline-first indicator | **Built** | Sync banner and a sync screen with pending and failed items. |
| Icons, voice and colour over text; progressive disclosure of advanced modules | **Partial** | Icon-led layout. No voice, and every quick action is shown from the start (no progressive disclosure). |
| Shona and Ndebele toggles on all agronomy, financial and transport prompts | **Partial** | Mechanism, language setting, statement strings and an unreviewed draft file. No language is available until native speakers review it. |

#### C4. Pilot Programme: Cluster-Zero

| Proposed feature | Status | Evidence in the code |
|---|---|---|
| 500 multi-role participants: 100 farmer-transporters, 10 agronomist-agents, 3 contractors, 1 bank or MFI, 2 service providers, 1 auction floor or produce market, TIMB and AGRITEX officers, 1 anchor retailer or processor | **Not built** | Not started. |
| Days 1-30: standalone onboarding (feasibility, Snap & Solve) | **Not built** | Not started. |
| Days 31-60: input escrow and logistics dispatch | **Not built** | Not started. |
| Days 61-90: auction-floor or produce-market live test with settlement within the hour | **Not built** | Not started. |

## 4. Things the app showed that were not true (all fixed on 2026-11-04)

These mattered more than any missing feature, because a farmer may act on them. The 'Fix' column is what should be done; section 9 lists what was done.

| # | Where | What the farmer sees | What the code does | Fix |
|---|---|---|---|---|
| 1 | Ask Expert chat (`expert_chat_screen.dart`) | An expert or 'Transfarmation AI' replying within seconds | Keeps messages in memory only. Replies are canned text chosen by keywords. An attached photo always gets 'looks like Fall Armyworm... apply a contact insecticide immediately' | Remove the chat or replace it with the real escalation path (Crop Check, then the Advisory Desk). Never show a fixed diagnosis |
| 2 | Farm map (`farm_record_screen.dart`) | A 'GIS' map of fields | Draws polygons from the list index, not from any location | Replace with a field list, or capture real GPS points and draw those |
| 3 | Group buying | 'Funds locked in Smart Escrow until target hit' | There is no escrow | Remove the sentence. Do not say escrow until a licensed partner exists |
| 4 | Sell produce | 'Buyers can make counter-offers' | No offer mechanism | Remove, or build offers |
| 5 | Traceability | A QR code to verify origin | Points to `transfarmation.app/verify/<id>`, which is not served by this app | Add a verify page to Firebase Hosting, or hide the QR |
| 6 | Group buying progress bar | A threshold marker at a fixed 30% | The marker is drawn at a constant position (the code comment calls it 'simulated') | Draw the real threshold or remove |
| 7 | Services list | 'Partners' such as AgriFinance ZW, Farm Inputs Co | App shortcuts with invented partner names (shown when the table is empty) | Rename to 'Shortcuts' |
| 8 | Market prices | 'Price forecasts (coming soon)' | Honest label, but the whole prices screen has no live data | Seed prices, or hide the screen until a source exists |

## 5. The live backend

Counts of documents in the production Firestore project on 2026-11-04:

| Collection | Documents | What depends on it |
|---|---|---|
| commodity_prices | 0 | Market prices, home prices panel |
| weather_alerts / weather_forecasts | 0 | Weather, proactive weather alerts |
| farming_contracts | 0 | Contract opportunities |
| marketplace_products | 0 | Buyers' view of produce |
| experts / verified_experts | 0 | Expert list; answering escalations; lender approval |
| admins | 0 | Create savings groups; approve experts; refresh weather |
| savings_groups | 0 | Savings groups (only an admin can create one) |
| group_orders, cooperatives | 0 | Group buying |
| loan_offers | 3 (all flagged sample) | Loan offers screen shows demo lenders |
| iot_sensors, farm_inputs, subsidies | 0 | Sensors, input catalogue, subsidy tracking |

**Cloud Functions: none are deployed** (the project is on the free plan). That means no scheduled weather refresh, no savings or group-order totals, no forum alert push, and the server-command design is switched off (`kServerCommands = false`).

**What this means.** A new farmer registering today gets a working ledger, statement, feasibility plan, loans (applications only, since no lender can approve) and sharing controls, and empty screens for almost everything else. The app is not ready to put in front of pilot farmers until the reference data and the three roles (admin, verified lender, verified expert) exist.

## 6. Code and test observations

- **Size:** 246 Dart files across 31 feature folders and 11 core areas; 49 screens; 23 test files.
- **Test coverage by module.** Tested: financing (7 test files), ledger (7), feasibility (3), auth (3), diagnosis, farm records, home, weather (2 each), and one each for savings, group buying, inputs, market prices, knowledge, labour, notifications, data sharing, shell, sync, onboarding. **No tests:** advisory, community, contracts, credit desk, expert, IoT, marketplace, profile, services, traceability, splash. Several of these hold the findings in section 4.
- **Two farm concepts.** `features/farm` (farm profile used by the profile screen) and `features/farm_records` (fields, expenses, livestock) overlap. They have separate entities and repositories. Merge them or document the split.
- **Seed script in `lib/scripts`** prints to the console and writes mock data to Firestore. Move it out of `lib` so it cannot be shipped by accident.
- **Static content in code.** The seasonal calendar, crops, livestock and pests are compiled into the app. That is fine for offline use, but updating them needs a new release.
- **Server commands** (validated money writes) are written and tested but switched off until the project is on a paid plan. Until then the Firestore rules are the only check on money records.

## 7. Documents versus code

| Document | Statement | Reality |
|---|---|---|
| `modules_and_features.md` (earlier version) | Advisor Desk: 'farmer chat built' | The farmer-expert chat is simulated. Corrected |
| `modules_and_features.md` (earlier version) | Agronomy: 'weather alerts built' | The screen exists but has no live data and a fixed region. Corrected |
| `modules_and_features.md` (earlier version) | Ecommerce: 'group buying built' | Built on the phone; no live data, an undeployed totals function and a false escrow claim. Corrected |
| `feature_audit_report.md` | Weather and market prices described as reference modules that 'adhere successfully' | They have no data source in production |
| `feature_audit_report.md` 2d | 'Remaining placeholder buttons now say the feature is not available yet' | The simulated expert chat and fake farm map were not caught |
| `Transfarmation_Value_Proposition.docx` | '26 modules built and running' | 27 modules exist in code, but the live backend is empty, so 'running' overstates it |
| Spec (Principal's brief) | One data core, 12+ workspaces | Four workspaces exist |

## 8. Recommendations and their status

| # | Recommendation | Status |
|---|---|---|
| 1 | Remove or rewire the simulated expert chat | Done. Ask Expert now points to Crop Check and the Advisory Desk; the chat and its fake replies are deleted |
| 2 | Remove the invented farm map, 'Smart Escrow', 'counter-offers' and fixed threshold marker | Done |
| 3 | Fix or hide the traceability QR | Done. QR removed; the batch code is shown with a note that a public page is not available yet |
| 4 | Add tests for modules that had none | Partly done. Added: honesty guard, Ask Expert screen, weather region, crop calendar, provinces. Still untested: community, contracts, credit desk, IoT, marketplace, profile, services, traceability |
| 5 | Create the first admin, a verified lender and a verified expert in the live project | Admin done on 2026-11-04 (owner account `tinostaguta@gmail.com`). Verified lender and expert still to be approved by that admin in the app, for real people only |
| 6 | Seed or connect real reference data (prices, contracts, experts, inputs, a savings group) | Not done. Needs real data and a named person to keep it current. The app now says 'No prices have been published yet.' instead of implying a sync problem |
| 7 | Upgrade to the Blaze plan and deploy functions | Not done. A billing decision for the owner |
| 8 | Capture real GPS for farms and use it for weather | Done. 'Use my location' on Add farm; weather uses the nearest province to the farm; no farm location means no weather and a prompt |
| 9 | Complete the crop calendar (tomatoes; tobacco stages) | Done as drafts and now tied to each field's planting date. Needs an agronomist's review |
| 10 | TIMB, escrow, freight, auction floors, agents, service providers, national dashboard | Not done. Need partners, licences and agreements |

## 9. Fixes made on 2026-11-04

| Area | Change | Where |
|---|---|---|
| Ask Expert | Simulated chat and its pre-written fake conversation deleted. Screen now offers Crop Check, a working search, specialist details and an honest 'direct messaging is not available yet'. 'Ask AI Virtual Agronomist' banner replaced | `expert_list_screen.dart`; `expert_chat_screen.dart` removed; route removed |
| Expert ratings | An expert with no rating no longer shows a made-up 5.0 | `expert_remote_datasource.dart` |
| Farm map | Invented polygons removed; fields shown as a list with an empty state | `farm_record_screen.dart` |
| Farm GPS | 'Use my location' on Add farm saves latitude and longitude, with clear messages for denied or switched-off location; iOS permission texts added for location, camera and photos | `farm_forms.dart`, `device_location.dart`, `Info.plist` |
| Weather | Follows the farm's saved location (nearest of several towns per province, Mutoko and Mvurwi checked); no farm location shows a prompt; hard-coded '145 GDD' and '80% Risk' tiles removed | `zimbabwe_provinces.dart`, `weather_providers.dart`, `weather_screen.dart` |
| Crop calendar | Tobacco now has topping, reaping and grading; tomatoes added (4 stages). Drafts for agronomist review | `weather_providers.dart` |
| Group buying | 'Smart Escrow' line, fixed threshold marker and 'save 15-30%' removed; the discount shown is the real one | `group_buying_screen.dart` |
| Marketplace | 'Buyers can make counter-offers' replaced with what the toggle really does | `sell_produce_screen.dart` |
| Traceability | QR to a non-existent page removed; 'Verified Data' relabelled as entered by the farmer | `traceability_screen.dart` |
| Market prices | Dead 'View Heatmap', 'Price Alerts' and a fake forecast switch removed; empty state says no prices have been published | `market_price_screen.dart`, `home_live_widgets.dart` |
| Services list | Invented partner names in the fallback list replaced by the app's own shortcuts | `services_sqlite.dart` |
| Seed script | Moved out of `lib/` so it cannot ship in the app | `tool/` |
| Regression guard | A test fails the build if any of the misleading claims returns | `test/honesty_guard_test.dart` |
| New tests | Provinces (including a check that the list matches the weather function), weather region from farm location, crop calendar, Ask Expert screen. Whole suite passes | `test/` |

**Found while fixing, missed by the first pass:** the hard-coded weather tiles, the dead price buttons and the invented default 5-star rating. A word search for 'fake' or 'mock' did not find them; reading each screen did. Other screens may hold similar hard-coded figures, so a screen-by-screen read is still worth doing before the pilot.

## 10. What only the owner can do

1. **First admin: done.** On 2026-11-04, at the owner's request, `admins/KI4uDXlSwJS3VrerVmog9eZqSeg1` was created for `tinostaguta@gmail.com`. After signing in, Profile shows an Administration section.
2. **Approve verified lenders and experts** in the app, as that admin (Profile, then the experts admin screen). Only real people should be approved.
3. **Provide reference data** and name who keeps it current: market prices, buyer contracts, the input catalogue, at least one savings group, specialists.
4. **Upgrade the Firebase plan to Blaze** so the weather refresh and group totals can be deployed. Set a budget alert.
5. **Have an agronomist review** the new tobacco and tomato calendar entries and the knowledge-base content.
6. **Partner-dependent work** (TIMB, escrow, freight, auction floors, agents): agreements and licences first.

## 11. How this audit was done

- Read the Principal's brief, the Value Proposition, the modules document, the feature audit report and the go-to-market audit.
- Searched `lib/` for each capability (for example biometric, escrow, freight, auction, OCR, voice) and read the code of every module that appeared to implement a feature.
- Searched for placeholders, simulated behaviour and hard-coded data, then read each hit.
- Queried the live Firestore project for document counts in the collections each module reads.
- **Not done:** running every screen on a device, load testing, security testing of the rules against an emulator, or reviewing the Cloud Function code line by line. A 'Built' verdict means the code does the thing, not that it has been field-tested.

## 12. Second pass, 2026-11-04 (screen-by-screen read, real prices, tests)

**More invented or overstated content found and removed** (the first pass missed these because a word search does not find hard-coded numbers; reading each screen did):

| Where | What it showed | Now |
|---|---|---|
| Savings screen | A "New Tractor Deposit" goal at $650 of $1,000, and a "Consistent Saver" badge, to every farmer | Removed |
| Traceability | A harvest date of "2 days ago" and "Grade A" for every batch, and every field with a crop counted as harvested | Only fields marked harvested; date and grade shown as "Not recorded" |
| Market prices | Tips claiming "auction floors offer best tobacco prices" (2026 contract sales averaged more) and "sell post-harvest for 15-25% higher" | Replaced with sourced statements; subtitle no longer says "real-time" |
| Profile | "Verified User" for anyone signed in | "Signed in" |
| Contracts | "Guaranteed market", "Fixed prices" | Described as what a contract may offer; read the terms |
| Ledger, onboarding, feasibility | "a verified history", "a Plan Your Bank Accepts", "Looks bankable" | Reworded; no bank or verification is claimed |

**A real bug found by loading real prices:** the Market Prices screen read old column names and would have failed once prices synced. Separately, nine reference-data screens (prices, products, inputs, posts, weather, contracts, cooperatives, experts, services) did not refresh when the first cloud pull finished, so a new user saw empty lists until reopening the screen. Both fixed and tested.

**Real prices.** Ten sourced prices were loaded on 2026-11-04 (see `docs/reference_data/`). Maize, soya and sunflower were confirmed by two outlets (Pindula News and Equity Axis) and their reported percentage rises match; cotton and tobacco were confirmed by Newsday. The Grain Marketing Board's own statement was not found. Held back: tomatoes, the 2027 winter wheat planting price (single outlet), and eight items with no published price.

**Tests.** The suite is now 215 tests. Modules that gained tests: contracts, marketplace, community, profile, IoT, services, traceability and credit scoring. Still without tests: the credit desk screen and the advisory desk screens.

**Larger features not started in this pass:** USSD/SMS (needs a provider), local encryption (needs a device spike), server enforcement of data sharing (needs a recipient identity), and all partner-dependent modules. Built since: field boundaries, the planting-date calendar and buyer offers (offers rules awaiting deployment).

**Performance note.** On a slow connection the app took about 25 seconds to start in testing, mostly downloading a 7 MB rendering file and a 5 MB script. For farmers on weak mobile data this matters; self-hosting the renderer and measuring on a real low-end phone should come before the pilot.
