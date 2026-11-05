# Transfarmation: Modules and Proposed Features from the Principal

*Compiled 2026-11-04 from the Principal's brief (`docs/transfarmation_specifications.md`) and the Value Proposition document. For the Principal and the product team.*

## At a glance

- **13 platform players** the Principal wants served.
- **16 modules and workspaces**, in 4 build phases (93 proposed features): 6 are the farmer modules the brief names directly, and 10 are the market, advisory and institutional modules built from the rest of the brief.
- **4 cross-cutting capabilities** that tie the modules together (20 proposed features): the workspace engine, multi-role identity, the master dashboard, and the Cluster-Zero pilot.
- **113 proposed features in total.**
- **Guiding rule from the brief:** every player must get standalone value from day one, with no reliance on network effects. The lowest-common-denominator farmer, transporter or agent must be served first, or the platform becomes a white elephant.

**How this relates to the app today.** The app has 27 product modules, but they do not map one-to-one to the Principal's 16. Many app modules (savings groups, group buying, labour, community, knowledge base) are not in the brief, while several of the Principal's modules (TIMB sync, freight, auction floors, escrow, agent console) are not built. The status below is for the Principal's modules as at this date. It is based on the app's screens and a code search, not a test of each feature.

## Modules by phase

| # | Module | Phase | Features | App status |
|---|---|---|---|---|
| 1 | Bankable Feasibility & Offtake Agreements | Phase 1 | 7 | Partial |
| 2 | Agronomy: Snap & Solve Diagnostics | Phase 1 | 7 | Partial |
| 3 | Accounting & Digital Ledger / Input Escrow | Phase 1 | 8 | Partial |
| 4 | TIMB Biometric Registry Sync | Phase 2 | 3 | Not built |
| 5 | Statutory Levy & Environmental Compliance | Phase 2 | 4 | Partial |
| 6 | Horticulture Expansion (Tomatoes) | Cross-phase | 6 | Partial |
| 7 | Freight Matching & Escrow Settlement | Phase 3 | 8 | Not built |
| 8 | Refrigeration & Storage | Phase 3 | 5 | Partial |
| 9 | Consumer, Retailer & Offtaker Integration | Phase 4 | 9 | Partial |
| 10 | Tobacco Auction Floors & Commodity Exchange | Phase 4 | 7 | Not built |
| 11 | Marketing & CRM | Phase 4 | 4 | Not built |
| 12 | Ecommerce Marketplace | Phase 4 | 5 | Partial |
| 13 | Advisor Desk | Cross-cutting | 5 | Partial |
| 14 | Agent Console | Cross-cutting | 5 | Not built |
| 15 | Service Provider Portal | Cross-cutting | 5 | Partial |
| 16 | Government & Policy Insights | Cross-cutting | 5 | Partial |

Phase gates (from the Value Proposition): **1** farmers activate and keep using the app, and a lender or contractor accepts a plan; **2** signed TIMB agreement and working integration (the POTRAZ data licence is needed earlier); **3** transporters paid on confirmed delivery within the target time; **4** forward contracts signed and repaid through the waterfall in the pilot cluster.

## The 16 modules and their proposed features

### 1. Bankable Feasibility & Offtake Agreements
*Phase 1 · Serves: Farmers, contractors, banks*

- Digital farm profiling: drop a GPS pin; auto-detect soil type, local rainfall history and acreage
- Automated bankable feasibility generator: 24-month cash flow, input requirement schedule and yield model, in minutes and offline
- Pre-vetted digital offtake agreements and bankable project templates that skip long loan application steps
- Smart offtake matcher: standard contract templates from licensed contractors (minimum input packages, grading standards)
- Every contract clause shown in plain Shona and Ndebele
- Instant digital sign-off with a cryptographically secured contract
- Live credit-scoring ledger built from real input use, so banks can lend to the smallest grower

**App status:** Partial. Feasibility plan and PDF are built; the contract view is partial; digital signatures and the live credit-scoring ledger are not built.

### 2. Agronomy: Snap & Solve Diagnostics
*Phase 1 · Serves: Farmers, agronomists, contractors*

- GPS field mapping and auto-boundary set-up
- Hyper-local weather and satellite feed: frost, storm and dry-spell alerts, irrigation scheduling
- Offline pest and disease detection from a photo, with severity rating, exact local remedy and where to buy the input
- Crop-specific growth calendars (tobacco: seedbed, topping, priming, curing, grading; tomatoes: transplanting to harvest)
- Timed action prompts by push notification or SMS (basal fertiliser, top dressing, curing preparation)
- A recommended chemical or fertiliser creates a draft ledger expense and signals the input escrow
- Crop log kept as an unalterable good-agricultural-practice audit trail for TIMB and export markets

**App status:** Partial. Symptom check with confidence and human escalation, a knowledge base, a crop calendar (maize, tobacco, tomatoes and others) and weather that follows the farm's saved GPS point are built. The weather feed has no live data yet. Field boundaries (recorded by GPS) and a planting-date calendar are built; the stage timings are drafts for an agronomist to review. Photo recognition and satellite feeds are not built.

### 3. Accounting & Digital Ledger / Input Escrow
*Phase 1 · Serves: Farmers, banks, contractors, input suppliers*

- Zero-typing expense tracking: a photo of a receipt is read (OCR) and filed in the right category
- Voice-note logging in Shona, Ndebele and English
- Ring-fenced input loans held in an input escrow account, not paid as cash
- Milestone-based release of inputs or vouchers, unlocked when the agronomy stage is confirmed
- Live cost-versus-revenue profitability dashboard
- Automatic waterfall at sale: loan repayment, then statutory levies, then net profit to the farmer's wallet
- Unalterable digital financial history, so banks need no physical verification
- Instant credit scoring after about three seasons of clean data, without title deeds

**App status:** Partial. Ledger, sale settlement lines (levy and loan deduction), farmer statement, loans and repayment tracking are built; receipt OCR, voice logging, escrow and the automatic waterfall are not.

### 4. TIMB Biometric Registry Sync
*Phase 2 · Serves: Regulators (TIMB), contractors, farmers*

- Sync with TIMB's Biometric Grower Registration System: digital ID, thumbprint hash and farm GPS bound to the profile
- Side-marketing prevention: when a bale is logged for transport or delivery, grower number and GPS origin are cross-checked and unauthorised sales flagged
- End of manual registration queues

**App status:** Not built. Needs a TIMB agreement and API access.

### 5. Statutory Levy & Environmental Compliance
*Phase 2 · Serves: Regulators (TIMB, EMA), farmers, exporters*

- Automatic levy and reforestation-fee deductions at the point of sale
- Compliance certificates issued automatically
- Real-time logging of curing fuel: sustainable coal, approved eucalyptus woodlots (for example Sustainable Afforestation Association) or indigenous timber
- Immediate compliance clearances needed for export permits

**App status:** Partial. A levy percentage can be deducted when a sale is recorded; automated remittance, certificates and fuel-source logging are not built.

### 6. Horticulture Expansion (Tomatoes)
*Cross-phase · Serves: Tomato growers, urban buyers, supermarkets*

- Same architecture reused by configuration, not rebuilt
- Cold-chain and cold-room telemetry replace curing-barn tracking
- Spot-market aggregator replaces the auction floor (Mbare Musika, regional hubs)
- Staggered planting planner to avoid gluts
- Daily price signals
- One-tap harvest listing

**App status:** Partial. Market prices and produce listings exist; the planner and spot-market features are not built.

### 7. Freight Matching & Escrow Settlement
*Phase 3 · Serves: Farmers, transporters, contractors, receivers*

- Load logging: weight, destination and pickup GPS pin
- Dispatch matching, 'Uber for agriculture': first-mile (carts, tractors), middle and long-mile (2-tonne trucks, kombis, haulage rigs)
- Freight fee locked in escrow when the job is accepted
- QR proof of delivery: driver scans at loading, receiver scans at drop-off
- Instant release of escrow to the transporter's mobile wallet or bank on confirmed delivery
- Backhaul optimisation: notify drivers of crop pickups near their drop-off point
- Transport costs logged automatically in the farmer's ledger
- Transport records verified against the grower's registered quota (for TIMB)

**App status:** Not built.

### 8. Refrigeration & Storage
*Phase 3 · Serves: Farmers, storage owners, retailers*

- Booking of cold rooms and curing barns
- Shelf-life timers
- Temperature and humidity telemetry
- Temperature-breach alerts
- Proof that storage conditions were kept

**App status:** Partial. An IoT sensor dashboard exists; booking, shelf-life timers and breach alerts are not built.

### 9. Consumer, Retailer & Offtaker Integration
*Phase 4 · Serves: Manufacturers, retailers, consumers, farmers*

- Virtual commodity exchange: buyers post forecast demand (volume, dates, grade)
- Algorithmic aggregation of farming clusters to meet that demand months before harvest
- Forward contracts and upstream procurement automation
- Standardised digital grading logs and a quality lock agreed before dispatch
- Cold-chain integrity dashboards for retailers
- Scan-to-origin QR traceability for consumers
- Direct-to-consumer bulk marketplace for consumer co-ops and urban buyers
- Automated procurement and inventory sync for retailers
- Escrow-backed payment on acceptance

**App status:** Partial. Harvest batch records and basic marketplace listings exist. The batch QR was removed because its verify page does not exist. Forward contracting, grading and cold-chain dashboards are not built.

### 10. Tobacco Auction Floors & Commodity Exchange
*Phase 4 · Serves: Farmers, auction floors, buyers, TIMB, transporters*

- Digital bale tagging with tamper-proof QR or RFID tied to the grower's TIMB profile
- Virtual arrival slots so trucks do not queue
- Fast-track intake scanning of weight, moisture and preliminary grade
- Hybrid bidding: electronic bids alongside floor bidding
- Real-time grade arbitration logged by an AGRITEX or TIMB inspector
- Within-the-hour settlement waterfall: loan repayment, levies, transport escrow, net proceeds to wallet
- Digital spot market for tomatoes and grain with dynamic price boards and instant lot clearing

**App status:** Not built. Needs an auction-floor partner.

### 11. Marketing & CRM
*Phase 4 · Serves: Farmers, buyers*

- Offline contact book of buyers and enquiries
- Deal pipeline
- Shareable produce profile with ratings and delivery record
- Direct connection to auction floors and processors, removing unnecessary agent layers

**App status:** Not built. A produce listing screen exists.

### 12. Ecommerce Marketplace
*Phase 4 · Serves: Farmers, input suppliers, equipment owners*

- Verified-seller catalogue and offer comparison (including counterfeit-seed protection)
- Escrow voucher redemption
- Equipment-as-a-service booking
- Group buying of inputs
- Produce listings and buyer offers

**App status:** Partial. Marketplace, inputs, group buying and subsidy screens are built on the phone, but live data is empty and group totals need an undeployed function. Buyer offers (make, accept, decline, withdraw) are built, but their cloud rules are not yet deployed so they do not sync live. Escrow and seller checks are not built, and the screens no longer claim them.

### 13. Advisor Desk
*Cross-cutting · Serves: Agronomists, economists, farmers*

- Crop-stress caseload dashboard to monitor many farms remotely (sensor and satellite feeds)
- Escalation queue for diagnoses needing a human
- Advisory session scheduling
- Paid advice marketplace: farmers book advisory slots or buy custom fertiliser and chemical schedules
- Practice management and reporting

**App status:** Partial. The escalation queue and expert approval are built, but the live project has no verified expert. The simulated chat was removed; Ask Expert now leads to Crop Check and the escalation queue. Direct messaging, remote monitoring, booking and the paid marketplace are not built.

### 14. Agent Console
*Cross-cutting · Serves: Agents and middlemen, contractors*

- Verified broker portal: agents act as local aggregators or extension officers on commission
- Client roster and cluster performance metrics
- Automatic commission engine paid through escrow
- Digital receipts and aggregation logs
- Ghost-farmer fraud detection

**App status:** Not built.

### 15. Service Provider Portal
*Cross-cutting · Serves: Implement, mechanisation and input suppliers*

- Equipment-as-a-Service hub: booking of tractor hours and curing barns backed by escrow
- Regional input-demand insights and heatmaps, so stock is positioned where needed
- Inventory positioning data
- Disbursement logs
- Escrow-backed payment on service delivery

**App status:** Partial. A service-partner directory exists; equipment booking, demand insights and escrow payments are not built.

### 16. Government & Policy Insights
*Cross-cutting · Serves: Ministry of Agriculture, regulators*

- National macro-intelligence dashboard: crop progress, estimated tobacco volumes, food-security indicators
- Early-warning maps for drought and pest outbreaks
- Transparent digital input vouchers (Pfumvudza, Intwasa) that remove leakage and ghost beneficiaries
- Regulator reports: levy tallies, compliance logs
- Privacy-safe aggregation: no personal records exposed

**App status:** Partial. A subsidy tracking screen exists; the national dashboard and early-warning maps are not built.

## Cross-cutting capabilities

### C1. Role-Based Workspace Engine
*One data core with a 'lens' per participant, not 12 separate apps*

- One identity, many roles, switch without signing out
- Workspaces for 12+ participant types: farmers, advisors, consumers, contract intermediaries, bankers, service providers, government, regulators, manufacturers, auction floors, agents, transporters
- Role-based access: each participant sees only what their function needs
- Event chain across workspaces (pickup, escrow lock, quota check, loan deduction, credit-score update)
- Operational, tactical and strategic live reports instead of static PDFs

**App status:** Partial. Four workspaces (Farmer, Lender, Buyer, Expert) plus an admin view are built, with role switching.

### C2. Multi-Role Identity & Integrity
*A farmer can also be a transporter; an agronomist can also be an agent*

- Single sign-on with national ID or TIMB grower number
- Shared wallet across roles (transport earnings pay the farm's input loan)
- No self sign-off of proof of delivery: an independent receiver must confirm
- Audit trail of who grew, hauled and sold what, by biometric ID

**App status:** Partial. Multi-role switching is built; national ID or TIMB number registration, a shared wallet and the proof-of-delivery rule are not.

### C3. Unified Master Dashboard UX
*Simple like WhatsApp or mobile money*

- Role lens switcher and a global metric mirror (finance, escrows, alerts, weather and market indices)
- Farmer hero card with the next action; quick-action dial (Snap & Solve, Book Transport, My Ledger)
- Transporter freight radar and one-tap proof of delivery
- Banker and contractor risk heatmap and live waterfall dashboard
- Offline-first indicator
- Icons, voice and colour over text; progressive disclosure of advanced modules
- Shona and Ndebele toggles on all agronomy, financial and transport prompts

**App status:** Partial. Role switcher, home screen, offline sync indicator and quick actions are built; the metric mirror, wallet and heatmaps are not.

### C4. Pilot Programme: Cluster-Zero
*A 90-day programme, not software*

- 500 multi-role participants: 100 farmer-transporters, 10 agronomist-agents, 3 contractors, 1 bank or MFI, 2 service providers, 1 auction floor or produce market, TIMB and AGRITEX officers, 1 anchor retailer or processor
- Days 1-30: standalone onboarding (feasibility, Snap & Solve)
- Days 31-60: input escrow and logistics dispatch
- Days 61-90: auction-floor or produce-market live test with settlement within the hour

**App status:** Not started. See the go-to-market audit for the calendar problem.

## The 13 players and their headline value

| # | Player | Headline value proposition |
|---|---|---|
| 1 | Farmers (formal and communal) | Feasibility and offtake, agronomy, accounting, logistics and storage, marketing and CRM |
| 2 | Advisors, agronomists, economists | Practice management dashboard and a paid advice marketplace |
| 3 | Consumers | Scan-to-origin traceability and a direct bulk marketplace |
| 4 | Contract farming intermediaries | Side-marketing prevention engine and live portfolio monitoring |
| 5 | Bankers and financiers | Algorithmic credit scoring and escrow with automatic repayment |
| 6 | Service providers | Equipment-as-a-Service hub and targeted input distribution |
| 7 | Government | National dashboard and transparent input subsidies |
| 8 | Regulators (TIMB, EMA, AGRITEX) | Automated compliance and levy gateway |
| 9 | Manufacturers and offtakers | Upstream procurement automation and grading integration |
| 10 | Tobacco auction floors / exchanges | Digital bidding and floor management |
| 11 | Agents | Verified broker portal |
| 12 | Logistics and transport | Freight matching and instant escrow settlement |
| 13 | Retailers | Automated procurement and cold-chain integrity logs |

## Notes

- **Counting method.** The Principal's brief describes modules in several places: six farmer modules in the opening list, then deep-dives on feasibility, the TIMB gateway, logistics, accounting and escrow, offtaker integration, agronomy and auction floors, then the workspace engine and dashboard. The Value Proposition document consolidates these into 16 modules and workspaces, and this document follows that grouping so the numbers match.
- **Features are as proposed**, not as committed. Several depend on partners or regulators (TIMB access, bank or payment-provider escrow, auction-floor integration) and on the licences set out in the go-to-market audit.
- **Terms to confirm with counsel before use in marketing:** escrow, guaranteed, bankable, cryptographically secured, instant credit scoring.
