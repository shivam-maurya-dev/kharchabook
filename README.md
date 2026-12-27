# KharchaBook 📒

**Track every rupee. 100% offline. 100% private.**

KharchaBook is a full-featured, offline-first expense tracker built with Flutter
for Indian users — students, families, freelancers and small shopkeepers.
No account, no server, no ads: your money data never leaves your phone.

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter)
![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart)
![Platform](https://img.shields.io/badge/Platform-Android-green)
![License](https://img.shields.io/badge/License-Proprietary-red)
![CI](https://github.com/shivam-maurya-dev/kharchabook/actions/workflows/flutter.yml/badge.svg)

## Screenshots

| Home | Add Transaction | Reports | History |
| --- | --- | --- | --- |
| _screenshot coming soon_ | _screenshot coming soon_ | _screenshot coming soon_ | _screenshot coming soon_ |

> Add screenshots in `assets/screenshots/` and link them here after first run.

## Features
- Voice entry (Hinglish/Hindi/Gujarati/English, on-device parsing, preview before save)

### v2.13 — Mega update (All Features hub in the side menu)
- 📚 **Books** — Personal / Home / Shop / Freelance ledgers, switch anytime
- 🗑️ **Trash** — soft delete with restore; totals exclude trashed entries
- 🏦 **Bank statement import** — duplicates skipped, merchants cleaned
  and auto-categorised, one-tap undo of the whole import
- 🔒 **Encrypted backup** — password-protected backup + auto-backup
  reminder (backup format v8, older backups still restore)
- 📈 **Forecast**, ✉️ **envelopes** with rollover, 🔖 **saved views**,
  🏷️ **subcategories**
- 🧾 **GST & tax** — GST rate per entry, tax documents/ITC, CA CSV
  export for the financial year, per-person statement PDF
- ✅ **Reconciliation** — cleared flags + real-vs-app balance checks
- ✈️ **Travel books** (multi-currency, rate + budget), 💳 **debts**
  (APR / minimum payment), 🔐 **month lock**, edit history
- 🇮🇳 **Lakh format** (₹1.25 L) and **large text** options
- 📱 **Widget** with today + safe-to-spend and Add/Voice buttons
  (masked when hidden/PIN-locked), **Quick Settings tile**, voice /
  all-features shortcuts, deep links and share-text quick-add

- 🫧 **Liquid Glass tab bar** — floating frosted-glass pill; the
  selected tab's liquid bubble slides, stretches and settles with an
  elastic wobble (same Home / History / Reports / Settings tabs)
- ✨ **Mobile UI patterns** — partial swipe in History revealing
  View / Edit / Delete (3D flip-in, card stays visible), skeleton
  loading placeholders, goal-creation Stepper, and a
  speed-dial Add button (Expense / Income / Transfer)
- ☰ **Side menu** — hamburger button opens every feature (udhaar, split, cards/EMI, calendar, templates, wallets, budgets, goals, reminders, categories); bottom bar keeps Home, History, Reports, Settings, and Settings holds only settings

- 💰 **Income, expenses & transfers** between wallets
- 👛 **Wallets / accounts** — Cash, Bank, UPI and custom wallets with live balances
- 🎯 **Budgets** — overall and per-category monthly limits with near/over-budget alerts
- 🏁 **Savings goals** — target, saved amount and progress bar
- 🔔 **Bill reminders** — local notifications, overdue highlighting; paying records the expense
- 🔁 **Recurring transactions** — daily/weekly/monthly/yearly, auto-posted on app start
- 📊 **Reports** — date-range filter (presets + custom), animated 3D
  summary cards, donut + category bars, income-vs-expense bars,
  daily trend line, top expenses, wallet split and insights
- 🔍 **History** — search, date-range + type/category filters, sort by date/amount
- 📄 **Export** — PDF report and CSV, share on WhatsApp or email
- 💾 **Backup & restore** — validated JSON backup (incl. categories/settings), file restore, CSV import/export
- 🔐 **PIN lock** — animated domino PIN entry (correct PIN topples the
  boxes one by one; wrong PIN stops at the second box, red shake, reset),
  salted-hash storage, attempt lockout, relock on background
- 📎 **Bill photo attachment** — camera/gallery receipt photos
- 🗣️ **Hindi / Gujarati / English** main-label language setting
- 🌙 **Dark / light theme**
- 🌍 **Multi-currency** — INR, USD, EUR, GBP, AED
- 🏷️ **Custom categories**, onboarding, empty states, form validation

### v2.0 — big update
- 👆 **Biometric unlock** (fingerprint/face) + hide-balances toggle + auto-lock
- ⚡ **Fast entry** — calculator amount (`120+80`), 1-tap templates, payee autocomplete, tags, search by amount/payee/tag
- 🛡️ **Safe-to-spend per day**, 80% budget notification, budget rollover, salary-day month, calendar view
- 📒 **Udhaar ledger** — lent/borrowed per person, partial repayment, WhatsApp share, UPI settle link
- 👥 **Split with friends** — groups, equal split, who-owes-whom, simplify debts, settle up (offline)
- 📱 **Home-screen widget** (balance + month expense) and app shortcuts
- 💳 **Credit cards, EMI tracker, subscriptions and net worth**
- 🧾 **Receipt OCR** — bill photo auto-fills amount and date (ML Kit, on-device)

### v2.3 — scanner inside the Add form
- 🔍 **Scan button on every tab** — Expense, Income and Transfer each
  have a Scan button in the Add form. The ML Kit document scanner
  straightens/cleans the bill photo (gallery import included, so UPI
  screenshots work too), then amount, payee, date, category and
  payment mode auto-fill that tab's form — edit anything, then Save.
  Plain camera fallback if the scanner is unavailable
- 🏷️ **Amount chips in one row** — every amount read from the scan
  sits in a single horizontal scrolling row under the amount field,
  best first (no chip grid pushing the form down)
- 🗑️ **Paste-SMS drafts page removed** — scanning lives in the form
  now; the home-header scanner icon and drafts inbox are gone.
  Screenshots shared into the app open the review screen directly
  (held safely and offered after unlock if the app was PIN-locked)

### v2.1 — attach-bill upgrade
- 📸 **UPI screenshot parsing** — attach or share a Google Pay / PhonePe /
  Paytm / BHIM screenshot: payee, amount, date-time, UPI id and UTR are
  read automatically; received money becomes income, failed payments are
  flagged instead of logged
- 🧾 **Smart bill reading** — shop name, grand total (subtotal/tax/cash
  traps handled), GSTIN, invoice number, lakh-format amounts
- ✅ **Review screen** — every field colour-coded by confidence, duplicate
  warnings (same UTR / same photo / same amount+day), one-tap correction.
  ALL amounts and dates read from the bill appear as labelled chips
  ("₹975.60 • Amount Payable by Due Date") — tap the correct one
- 🧠 **Learns your shops** — category is remembered by UPI id, GSTIN or
  shop name, so repeat bills categorise themselves; the amount label you
  pick (e.g. "net payable" on a light bill) is also remembered per
  merchant, so the next bill pre-selects the right amount
- 📥 **Share import** — share a screenshot from a payment app into
  KharchaBook and the review screen opens straight away
- 🇮🇳 **Hindi bills** — Devanagari OCR second pass (Gujarati script is not
  supported by on-device ML Kit; amounts/dates still read)
- 🎨 **20 real app themes** — 10 design families x 2 colours (Dark
  Premium, Neon, Paper Notebook, Clean White, Colorful, Ocean, Sunset,
  Forest, Royal, Minimal Grey); card/button/app-bar/density/background
  all change, mini-mock preview in Settings, applied app-wide
- 🔤 **20 text designs (fonts)** — separate picker with English + Hindi +
  Gujarati preview; 16 fonts carry Hindi/Gujarati glyphs, the rest fall
  back to system Noto Sans so no script ever breaks
- 👆 **Fingerprint unlock** — on the PIN screen, with enrolment checks and
  a clear reason shown if it cannot run (never fails silently)

## Tech Stack

| Area | Technology |
| --- | --- |
| Framework | Flutter (Material 3) |
| Language | Dart |
| Database | SQLite (`sqflite`) — offline-first |
| Charts | `fl_chart` |
| Export | `pdf`, `printing`, `share_plus` |
| Settings | `shared_preferences` |
| CI | GitHub Actions (analyze + test + build) |

## Architecture

Clean, layered architecture — easy to read, test and extend:

```
lib/
├── main.dart                  # App entry, onboarding + PIN gate, bottom navigation
├── core/                      # Theme, currency, validators, pure calculations
│   ├── app_theme.dart
│   ├── calculations.dart      # Testable money math (no Flutter/DB dependency)
│   ├── currency.dart
│   └── validators.dart
├── domain/                    # Plain models
│   ├── transaction.dart  wallet.dart  budget.dart
│   ├── goal.dart         reminder.dart  category.dart
├── data/                      # SQLite, settings, export/backup
│   ├── db_helper.dart
│   ├── settings_service.dart
│   └── export_service.dart
└── presentation/
    ├── state/app_state.dart   # ChangeNotifier state management
    ├── widgets/common.dart    # Empty states, transaction tile, dialogs
    └── screens/               # Home, History, Reports, Settings,
                               # Add/Edit, Wallets, Budgets, Goals,
                               # Reminders, Categories, Onboarding, PIN
test/                          # Unit tests for calculations & validators
```

## Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) 3.x
- Android Studio / VS Code with Flutter extension
- An Android device or emulator

### Run
```bash
git clone https://github.com/shivam-maurya-dev/kharchabook.git
cd kharchabook
flutter pub get
dart run flutter_launcher_icons
dart run flutter_native_splash:create
flutter run
```

### Test & build
```bash
flutter analyze
flutter test
flutter build apk --release
```

> First time only: if the `android/` folder is missing, generate platform
> folders with `flutter create . --project-name kharchabook` (it will not
> overwrite `lib/`), run `python3 tool/patch_android.py` for notification
> permissions, then run again.

## Roadmap

- [x] Local notifications for bill reminders
- [x] Hindi / Gujarati language support
- [ ] Home-screen widget with today's expense
- [ ] Google Drive backup (optional, user-controlled)
- [ ] Publish on Google Play

## Contributing

Contributions are welcome! See [CONTRIBUTING.md](CONTRIBUTING.md).

## Author

**Shivam Maurya** — Junior Software Developer, Surat, Gujarat

- Portfolio: https://shivam-maurya-dev.github.io/
- GitHub: https://github.com/shivam-maurya-dev
- LinkedIn: https://www.linkedin.com/in/shivam-maurya-99b9a0457/

## Privacy & Terms

- 🔒 [Privacy Policy](PRIVACY_POLICY.md) — data stays on your phone;
  no account, no server, no ads, no tracking
- 📜 [Terms and Conditions](TERMS.md)

Both are also readable inside the app: **Settings → Privacy Policy**
and **Settings → Terms and Conditions**.

## License

**Copyright (c) 2026 Shivam Maurya. All Rights Reserved.**

Proprietary — see [LICENSE](LICENSE). Copying, modifying, distributing,
reverse engineering, AI training use, or giving this code/design to any
AI tool to recreate it is strictly prohibited. The license notice must
not be removed. Unauthorized use may result in legal action.
