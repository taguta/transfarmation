# Transfarmation Features & Screens Audit
*Date: 2026-04-05. Updated 2026-10-29.*

A comprehensive architectural and functional scan of the `lib/features` codebase against the new **Day 1 Offline-First Single-Source-of-Truth Standard**.

---

## 1. Production-Ready & Architecturally Compliant Features
These modules have been successfully transitioned from scattered networks/snapshot streams to the strict **Instant Local-Queue Pattern**. The UI operates with zero latency, reads only from local SQLite, and syncs via the Delta Poller.

* **Farm Records (`/farm`, `/farm_records`)**
  * **Status:** 🟢 **Complete**
  * **Architecture:** Full SQLite offline syncing. Sub-objects (Fields, Livestock) are efficiently embedded in a single batch-write via `SyncService` preventing N+1 Firestore reads.
* **Traceability (`/traceability`)**
  * **Status:** 🟢 **Complete**
  * **Architecture:** Dummy data successfully stripped. UI queries `farm_fields` joined to `farms` on SQLite filtering `harvested` items to instantly render verifiable batches.
* **Savings & Groups (`/savings`)**
  * **Status:** 🟢 **Complete**
  * **Architecture:** Eager `sendTransaction()` network requests removed from repository. Cloud Function `rollupSavingsTransactions` deployed to maintain materialized `totalSaved` views.
* **Farming Contracts (`/contracts`)**
  * **Status:** 🟢 **Complete**
  * **Architecture:** Migrated strict offline pattern. Contract application IDs generated instantly on the client (`contractId_farmerId`).
* **Micro-Financing (`/financing`)**
  * **Status:** 🟢 **Complete**
  * **Architecture:** Applies `Loan` entities directly to the atomic sync queue. Applications carry the whole application and, if the farmer agrees, a feasibility summary. Offers come from verified lenders. A lender decides in the Credit Desk. The farmer records repayments (see section 2c). 
* **Group Buying & Inputs (`/group_buying`, `/inputs`)**
  * **Status:** 🟢 **Complete**
  * **Architecture:** Materialized views active via `rollupGroupOrderQuantities`. `GroupBuyingRepositoryImpl` rewritten to instantly store order requests offline.
* **Crop Diagnosis (`/diagnosis`)**
  * **Status:** 🟢 **Complete**
  * **Architecture:** Image inferences and histories saved seamlessly via `sync_queue` payloads. A symptom checker ranks conditions with a capped confidence, and a farmer can send a case to a human agronomist (see section 2c).

---

## 2. Previously Mock-Data Modules (now migrated)
The April audit found these on hardcoded dummy data. A code search on 2026-10-29 finds no `_dummy` lists and no `StateProvider<List<...>>` mocks; each now has a repository and provider. **Review depth before pilot:** data is local-first, but sync coverage and screens have not been re-audited end to end.

* **Labor Management (`/labor_management`)** uses `LaborRepositoryImpl` with `labor_sqlite.dart`.
* **IoT Devices (`/iot_devices`)** reads `sensorsProvider`. Not needed for the pilot; no live telemetry pipeline yet.
* **Community Forum (`/community`)** uses `CommunityRepositoryImpl` with local SQLite.

---

## 2a. Corrections found in the second pass (2026-10-29)
My first re-check searched only for `_dummy` and so missed hard-coded data. A fuller read found:
* **`/financing` ("My Financing") showed four invented loans, a made-up "Credit Score 72/100" and fixed totals.** It now reads the farmer's real loans, has working filters, an empty state and a loan-file PDF button. The invented credit score is gone, and nothing replaces it: a score is a regulated claim and needs a real method first.
* **Demo data seeding** (`DataSeeder`, a farm and loans under the guest id `farmer-001`) ran on every start. It now runs only when `REQUIRE_AUTH=false`.
* **Language picker did nothing.** Shona and Ndebele could be tapped but changed nothing. English is the only available language until reviewed translations exist.
* **Sync queue:** three queued types (`savings_group_join`, `notification_read`, `notification_mark_all_read`) had no handler and were deleted from the queue without ever reaching the cloud, so savings-group joins were lost. Group joins now sync to `savings_group_members` (rule deployed). Notification read state is device-only by design. Unknown types now stay queued instead of being dropped. A failed batch now counts retries properly (it used to reset them), and one run sends at most 400 items to stay under Firestore's 500-write limit.
* **Still open in sync:** items are marked synced locally *before* the batch commits, so a failed commit can leave a row showing "synced" while still queued. Fix by marking after commit.
* **Not checked:** other screens may still contain hard-coded sample values. The repayment and offers screens have since been rebuilt on real data (section 2c); the rest were not reviewed line by line.

## 2a-ii. Privacy gaps still open (found 2026-10-29)
* **Local data was not scoped per farmer (fixed 2026-10-29).** `LedgerRepository.getEntries()` read every row with no `farmerId` filter, so on a shared phone the second person could see the first person's ledger. Now:
  * The device remembers whose data it holds (`dataOwnerUid`). When a different account signs in, the previous person's per-farmer tables, sync queue and sync timestamps are cleared first (`AccountGuard`, `LocalDataCleaner`), so queued items can never be sent under someone else's account.
  * **Sign out** first tries to send pending changes. If some cannot be sent (no signal) the person must confirm that they will be deleted. It then clears the data and forgets the owner.
  * The app's providers are rebuilt whenever a signed-in person leaves, so nothing stays in memory.
  * The ledger query is also filtered by farmer, as a second layer.
  * **Residual gaps:** other local repositories still read without a farmer filter and rely on the clearing above. A device that held data before this change has no recorded owner and is treated as belonging to the first account that signs in. Guest mode (`REQUIRE_AUTH=false`) shares one demo identity. A person who force-closes the app without signing out leaves their data on the phone until the next person signs in, when it is cleared.
* **Sharing is recorded, not enforced.** The new sharing screen records who the farmer has shared with. Lenders and contractors are not yet restricted to active shares on the server.

## 2b. Added after the go-to-market audit (2026-10-29)
* **Farmer Statement (`/statement`)** is built from the ledger and loans (`FarmerStatement`, unit tested). It shows money in, money spent, loans owed and projected take-home.
* **Consent at registration** is stored as `consentVersion` and `consentAt` on the user profile.
* **Per-recipient sharing consent** (`data_shares`, schema v16): share four scopes with a named recipient, stop in one tap, history kept, loan-file export records the share.
* **Loan file (PDF)** built from the loan, ledger and shared plan (`LoanFilePdf`, tested).
* **Data deletion request**, **optional gender and age band** at registration, and **compressed chat photos**.
* **Sign-in guard** is on by default. Use `--dart-define=REQUIRE_AUTH=false` for testing.

## 2c. Second build round (2026-10-29)
What was added after the corrections above, and how far each piece has been checked.

**Farmer tools**
* **Ledger and sale settlement (`/ledger`, `/ledger/sale`).** A sale records gross value, levy and any loan deduction as linked lines, so the balance equals the net payout. Deleting one line removes the group, locally and in the cloud. Checked in a browser and by unit test.
* **Feasibility plan (`/feasibility`).** 24-month cash flow for tobacco and tomato templates, a bankable test (DSCR of at least 1.25) and a PDF to share with a lender. **The tobacco levy is a 2% placeholder, not a real rate.**
* **Crop and livestock check (`/diagnosis/check`).** Symptom matching returns a ranked list with a confidence that is capped by how many symptoms were ticked (50% for one, 70% for two, 80% for three, 85% from four). It never claims certainty and suggests a human review for serious conditions.
* **Alerts.** Weather and crop-stage alerts are generated on the device with fixed IDs, so they do not repeat. There is no push notification yet.
* **Repayments (`/financing/repayments`).** The farmer records payments they made to their lender; the app does not move money. The schedule is an even split of the amount borrowed over the repayment period, with paid, part paid and overdue states. **It excludes interest and fees, because a loan does not store its lender's rate; the screen says so.** Payments are append-only and sync to `loan_payments`.
* **Profile numbers** (farm size, loans, plans) come from real records.

**Professional desks (verified roles)**
* **Verification.** Nobody can make themselves an expert, lender or admin. An admin approves an application, which writes `verified_experts/{uid}`; admins are added by hand in `admins/{uid}`. Firestore rules read those records.
* **Advisory Desk (`/advisory-desk`).** A verified agronomist or veterinarian sees waiting cases, replies, and may change only the reply fields. The farmer sees the reply on the diagnosis card.
* **Credit Desk (`/credit-desk`).** A verified lender reviews pending applications (with an indicative score from the shared plan), approves or rejects with a note, and publishes or withdraws offers. A lender may change only the decision fields, and only on a pending application.
* **Admin (`/admin/experts`).** Approve or reject expert and lender applications.

**Checked live, with throwaway accounts that were deleted afterwards:** farmer to expert to farmer reply; lender decision reaching the farmer; offer publish; admin approval; owner rules (19 checks) and the `loan_payments` rule (8 checks). **Not checked:** attaching a photo to an escalation (a headless browser cannot open a file picker); the repayment screen in a browser (covered by a widget test); anything on a real Android or iOS device.

**Sync and security changes**
* Queued changes are now sent every 45 seconds and on sign-in, and the cloud is checked every minute (it was every 5). Before this, a change saved while online waited for the next launch.
* Screens now reload after a cloud pull (`syncTickProvider`). Before this, a reply or decision arrived in the database but the screen stayed stale.
* Workers, tasks, sensors, listings, bookings and notifications are now owner-only in Firestore (they were readable and writable by any signed-in user). Sync stamps `farmerId` on them. `iot_devices` and `traceability_logs`, which nothing uses, are closed. Records written before this change have no owner and are unreadable to their former writer until re-saved from the device.
* **Deployed rules match `firestore.rules`** as of 2026-10-29.

**Still open**
* Sync still marks a row "synced" locally before the batch commits (section 2a). Fix by marking after commit.
* Repayments are self-reported, with no lender confirmation.
* Demo seeding for guest mode (`REQUIRE_AUTH=false`) means guest data must never be carried into a real account. This was a deliberate decision, not an omission.
* Replies and decisions can take up to about two minutes to appear (45 second send, one minute pull), not instantly.

## 3. Read-Only / Reference Modules
These modules query data from external references or read-only Firebase collections. They require minimal writes and adhere successfully.

* **Market & Commodity Prices (`/market_prices`)** 
  * *Syncing remote datasets to local cache via standard polling.*
* **Weather Service (`/weather`)**
  * *External telemetry pipelines.*
* **Expert Knowledge Base (`/knowledge`, `/expert`)**
  * *Static/Admin managed remote configurations cache.*

---

## Conclusion and Next Steps
Core farmer features work offline. Remaining work before real farmers use it, in priority order (details in `transfarmation_specifications.md`):

1. **USSD/SMS fallback** for balance, delivery confirmation and alerts (A1).
2. **Shona and Ndebele** for farmer-facing text (A3).
3. **Enforce data-sharing consent on the server** for lender and contractor reads (I4). Recording consent and deletion requests (I5) are built; staff handling of deletion is not.
4. **Local encryption** of sensitive data.
5. **Partner-bank payments** (M3). Do not build funds-holding.
6. **Re-audit** every module for sync coverage, fix the mark-before-commit issue, run on real Android and iOS devices (including an upgrade from an older database), and load test on low-end Android.

Nothing in this list should be marketed as live until it ships.

## 2d. Fixes from the codebase review (2026-11-02)
The review found that some modules marked Complete above did not save anything. Changes made:

* **Farm Records:** "Add Farm" and a new "Add field" button now save real records (they only showed a message before). The fake "Log with Voice" button is gone.
* **Savings:** "Make Contribution" records the member's payment (it only showed a message before). Contributions count towards the group total only once a treasurer confirms them; members cannot confirm their own. "Create group" is admin-only and hidden from the app.
* **Loan offers:** "Details" shows the offer; "Apply for this" opens the application. Lenders see only applications the farmer submitted to lenders (`shareWithLenders`), and only payments on loans they decided.
* **Marketplace:** a farmer's listing is now published to `marketplace_products`, so buyers see it. The invented sample products are gone.
* **Sync:** a queued item is marked synced only after the cloud accepts it. A rejected item no longer blocks the rest of the queue. A change that would overwrite a newer cloud copy is kept and shown on the sync screen with Try again / Discard. Per-user data now arrives through real-time listeners instead of polling every minute. Reference data is read every 30 minutes.
* **Ledger:** cloud ledger lines are append-only. Removing a synced line marks it void instead of deleting it (schema v17).
* **Rules:** ledger, savings, group-order quantities, forum posts and product listings are validated; savings groups can only be created by an admin.
* **Functions:** the alert push now listens on `forum_posts` and sends only for verified experts. `onFarmModified` and `monitorIotTelemetry` are removed. Running totals are protected against duplicate trigger delivery.
* **Feasibility:** net profit and break-even no longer count loan principal as a cost. Loans longer than 24 months are amortised over their real term.
* **Honest labels:** remaining placeholder buttons now say the feature is not available yet. The fixed fertiliser "AI suggestion" and the simulated sensor pairing are removed, and "AI Diagnosis" is renamed "Crop Check".

**Still open:** GetX or Riverpod, and the SQLite queue or the design's command documents (an architecture decision); App Check; phone sign-in; push notifications on the client; photos in Cloud Storage; Shona and Ndebele.

## 2e. Money records are written by the server (2026-11-02)
Ledger lines, loan payments and savings contributions are no longer written by the phone. The phone creates a command at `users/{uid}/commands/{id}`; the `processCommand` Cloud Function validates it (amount above zero and under a limit, a date near today, the loan is the farmer's and approved, the savings group exists) and writes the record itself. The rules refuse any direct write to those three collections.

* **Result on the phone:** a row shows as waiting until the server reports `applied`. If the server `rejected` it, the row is removed (or, for a removal, restored) and a notification says why.
* **Removing a ledger line** sends `ledger.void`. If the line's own command has not been processed yet, the server retries the void later instead of rejecting it.
* **Savings:** a contribution counts towards the group total only after a treasurer or admin confirms it. Group membership is not checked yet because joining a group is still a request with no approval step.
* **Also fixed:** the cloud listener wrote an `isSynced` column to tables that do not have one (notifications, farm inputs, commodity prices), so those reads failed silently. It now writes only the columns a table has. A notification's read state is no longer reset by the cloud copy.

**Deploy in this order,** because an app that still writes directly is refused once the new rules are live:
1. `firebase deploy --only firestore:indexes` (a new index on `commands`; wait until it shows as built).
2. `firebase deploy --only functions` (adds `processCommand`).
3. `firebase deploy --only firestore:rules`.
4. Release the new app. Older app versions can no longer save ledger lines, loan payments or savings contributions, so require an update.
5. Set a TTL policy on the field `expireAt` for the `commands` and `processed` collections (Firebase console, Firestore, TTL), so finished commands are removed after 30 days.

**Not tested:** the rules and the function against the emulator (it cannot be downloaded in the review workspace). The validators have 14 unit tests (`cd functions && npm test`).

## 2f. Home summary built by the server (2026-11-02)
`users/{uid}/home/current` holds the farmer's cash in, cash out and what they owe, in whole cents (so repeated adding and removing cannot drift). Cloud Functions are its only writer.

* **Cash tiles** change in the same transaction that applies each `ledger.add` or `ledger.void`, so they cannot disagree with the ledger.
* **What is owed** (approved and disbursed loans minus recorded payments) is recomputed from scratch whenever a loan changes or a payment is created. An overpaid loan cannot hide what is owed on another.
* **First build:** until a baseline exists the summary is not touched (incrementing would show only new entries). The app asks for it with a `home.rebuild` command when the document is missing; the server reads the farmer's whole history once. A rebuild is refused if one finished in the last 10 minutes.
* **On the phone:** the summary is cached in `home_model` (schema v18). The home screen shows the server's figures when nothing is waiting, and the phone's own figures while changes are waiting, labelled "Ledger (N waiting)", so something entered offline always shows.
* **New phone or reinstall:** the farmer's ledger lines are now restored from the cloud (the ledger is server-written, so it is the record), and the home screen shows the server balance straight away.
* **Not built yet:** the hero (stage, next action) and the alerts list from the design. They need the farm calendar on the server; alerts are still generated on the phone.

**Deploy in this order:** `firebase deploy --only functions`, then `firebase deploy --only firestore:rules`, then release the app. Functions first, because the rules now allow a `home.rebuild` command that only the new function understands. Each farmer's first app open triggers one rebuild, which reads their entire ledger once.

**Not tested:** the rules and functions against the emulator. The arithmetic has 10 unit tests (`cd functions && npm test`, 24 in all).

## 2g. Direct writes while on the free plan (2026-11-03)

Cloud Functions need the Firebase Blaze plan, so money records are written by the phone again, with the rules as the only check. One switch controls this: `kServerCommands` in `lib/core/sync/command_types.dart` (now `false`).

What the rules enforce in this mode: a ledger line is created under the caller's own id with a positive amount and can later only be voided once; a loan payment must be on the caller's own approved or disbursed loan; a savings contribution needs membership of that group and cannot be pre-confirmed; a member joins only as themselves, under `<groupId>_<uid>`.

What is lost until commands are on: the server-built home summary (the app uses its own figures), a server verdict on each change, and the group totals maintained by functions. Amounts are checked for range, not for sums.

To turn commands on later: upgrade to Blaze, deploy the functions, restore the command-only rules (closed `write: false` on ledger entries, loan payments, savings transactions and group members), then set `kServerCommands = true`. The command code and tests are kept for that day.


## 2h. Fixes from the implementation audit (2026-11-04)
The module-by-module audit in `docs/implementation_audit.md` found screens that showed things that were not true. All were removed or corrected:

* **Ask Expert:** the simulated "Transfarmation AI" chat (canned replies, a fixed "Fall Armyworm" diagnosis for any photo) is deleted. The screen now leads to Crop Check and the Advisory Desk, and says direct messaging is not available yet.
* **Farm Records:** the invented "GIS map" is removed. Add farm now has "Use my location", which saves a real GPS point.
* **Weather:** follows the farm's saved location (nearest province). No location means no weather and a prompt. Hard-coded "145 GDD" and "80% Risk" tiles removed. Crop calendar now includes tomatoes and the full tobacco stages (drafts for an agronomist to review).
* **Group buying:** the "Smart Escrow" line, the fixed threshold marker and "save 15-30%" removed. **Marketplace:** the counter-offers promise removed. **Traceability:** the QR to a page that does not exist removed. **Market prices:** dead buttons and a fake forecast switch removed. **Services:** invented partner names replaced by the app's own shortcuts.
* **Regression guard:** `test/honesty_guard_test.dart` fails the build if any of these claims returns.

**Still open (owner decisions):** the live project has no admin, verified lender or verified expert, and no reference data (prices, contracts, experts, inputs, savings groups). No Cloud Function is deployed (free plan). See section 10 of the implementation audit.
