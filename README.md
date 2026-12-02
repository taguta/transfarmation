# Transfarmation

*People busy transforming their farming activities.*

An offline-first Flutter app (Android, web, desktop) that makes Zimbabwe's tobacco value chain transparent, financeable and compliant for smallholder farmers, designed to extend to horticulture and other African markets. Live web build: https://transfarmation.web.app

## Documents

| File | Purpose |
|---|---|
| [docs/transfarmation_specifications.md](docs/transfarmation_specifications.md) | Current product and requirements specification |
| [docs/go_to_market_audit.md](docs/go_to_market_audit.md) | Market research, validation and risks behind the spec |
| [docs/feature_audit_report.md](docs/feature_audit_report.md) | What is built and how ready it is |
| [docs/delivery_plan.md](docs/delivery_plan.md) | Work items by stage, dependencies and decisions needed |
| [docs/khula_learnings.md](docs/khula_learnings.md) | What we took from the Khula! toolkit and site, and what we left out |
| [docs/Transfarmation_Value_Proposition.docx](docs/Transfarmation_Value_Proposition.docx) | Stakeholder and partner document |
| [docs/archive/](docs/archive/) | Superseded material (original AgroLink spec) |

## Run

```bash
flutter pub get
flutter run -d chrome                           # sign-in is required
flutter run -d chrome --dart-define=REQUIRE_AUTH=false   # browse without an account (testing only)
flutter test
```

## Testing

```bash
flutter test                      # app tests
cd functions && npm test          # validators, cash arithmetic, and the command function on an in-memory Firestore
cd functions && npm run test:emulator   # security rules and triggers on the Firestore emulator (needs Java and firebase-tools)
```

## Structure

Feature-first Clean Architecture: `lib/features/<feature>/{domain,infrastructure,presentation}`. The UI reads only from local SQLite; writes go to a sync queue that reaches Firestore when online. Cloud Functions are in `functions/`; Firestore rules are in `firestore.rules`.

## Server commands (off by default)

Money records (ledger, loan payments, savings) can be sent to a Cloud Function as commands, which validates and writes them. That needs the Firebase Blaze plan. While `kServerCommands` in `lib/core/sync/command_types.dart` is `false`, the phone writes those documents itself and `firestore.rules` is the only check. See `docs/feature_audit_report.md` for how to switch commands on.

## Before onboarding real farmers

The data-controller licence from POTRAZ, a data protection officer, and legal review of contracts and payment wording come first. See section 4 of the specification.
