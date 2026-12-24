# Changelog

## [2.1.0] - 2026-12-24
### Added — attach-bill industry upgrade
- UPI screenshot parser (Google Pay / PhonePe / Paytm / BHIM): status
  (success/failed/pending), paid-to/received-from, amount, date-time,
  VPA and 12-digit UTR; received money logs as income, failed payments
  are blocked with a warning
- Receipt parser: shop name, grand-total candidate scoring (subtotal /
  tax / cash / change traps handled), date, GSTIN, invoice no., tax and
  subtotal, lakh-format amounts (1,00,000), Devanagari digits
- UPI-vs-receipt classifier with user override on the review screen
- Review-before-save screen: confidence colours (sure/check/missing),
  alternative amounts, duplicate warnings (exact UTR / exact photo /
  same amount+day+name), category suggestion
- Merchant learning: category remembered by UPI id > GSTIN > shop name
  (fuzzy), plus seed categories for common Indian merchants
- Share-to-app: share a screenshot from GPay/PhonePe/Paytm straight into
  KharchaBook; gallery multi-import; scanned-bill drafts inbox (batch
  review, nothing auto-saves, duplicates skipped)
- Hindi (Devanagari) OCR second pass when the Latin parse is weak
- DB schema v5 (merchant_rules, scan_drafts; utr/vpa/gstin/source/
  imageHash on transactions), backup v5, CSV payee/UTR columns
- Parser unit tests with sample GPay/PhonePe/Paytm/BHIM/receipt texts
- Minify stays OFF (v2.0.2 crash fix); no notification listener

## [2.0.2] - 2026-12-24
### Fixed
- Startup crash on some phones: disabled R8 minify/shrink in release
  (it could strip plugin/ML Kit classes), added keep rules, deferred
  shortcuts/widget updates, made notifications non-blocking at startup,
  added global error handling so the app always opens.


All notable changes to KharchaBook are documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/).

## [2.0.1] - 2026-12-24
### Removed
- UPI notification-listener auto-capture removed: Google Play Protect
  blocks sideloaded installs of apps requesting notification access
  (sensitive-data warning). Paste-SMS parser + draft inbox kept — no
  SMS or notification-access permission is requested.

## [2.0.0] - 2026-12-24
### Added
- Biometric unlock, hide balances, auto-lock on background
- Calculator amount entry, templates, payee autocomplete, tags,
  search by amount/payee/tag
- Safe-to-spend/day, 80% budget alerts, rollover, salary-day month,
  calendar view
- Udhaar ledger with partial repayment, WhatsApp share, UPI settle link
- Offline split expenses: groups, equal split, simplify debts, settle up
- Home-screen widget and app shortcuts
- Credit card cycle/due, EMI tracker, subscriptions, net worth
- Paste-SMS parser with draft inbox (approve/delete, dedupe)
- Receipt OCR (ML Kit) auto-fills amount/date from bill photo
- DB schema v4 (people, udhaar, split, cards, EMI, subscriptions,
  drafts, templates; payee/tags on transactions), backup v4 includes
  all new tables, Hindi/Gujarati labels for new screens, unit tests

## [1.1.0] - 2026-12-23
### Fixed / Added (industry-level audit fixes)
- Recurring transactions now auto-post missed occurrences on app start
- Bill reminders send local notifications; paying a bill records the
  expense and rolls recurring bills to the next due date
- PIN stored as salted SHA-256 hash (legacy PINs migrated), 5-attempt
  lockout, relock on background, current PIN required to change/remove,
  forgot-PIN recovery with warning
- Database migration (schema v3) that never drops user data
- App icon + splash screen generated from `assets/icon.png`
- Error handling with retry screen, controller disposal, double-submit guards
- CI no longer hides analyze/test failures
- Money keeps paise (₹250.50 no longer shows as ₹251)
- Wallets: create with type + opening balance, edit/rename, guarded delete
- Backup includes custom categories and settings, is validated before
  restore, and can be restored from a file; CSV import added
- Hindi / Gujarati / English language setting for main labels
- Bill photo attachment (camera/gallery, copied into app storage)
- Reports month picker (any month, not only current)
- Delete confirmations with Undo for transactions, wallets, budgets,
  goals and reminders

## [1.0.0] - 2026-12-23
### Added
- Income, expense and wallet-to-wallet transfers
- Wallets/accounts (Cash, Bank, UPI, custom) with live balances
- Monthly budgets: overall and per-category, with near/over-budget alerts
- Savings goals with progress tracking
- Bill reminders with overdue highlighting
- Recurring transactions (daily/weekly/monthly/yearly)
- Reports: category pie chart, 6-month bar chart
- History with search, type/category filters and sorting
- PDF and CSV export, share via any app
- Full JSON backup and restore
- PIN lock, dark/light theme, multi-currency (INR/USD/EUR/GBP/AED)
- Onboarding, empty states and form validation
- Custom categories
- Unit tests for calculations and validators
- GitHub Actions CI (analyze, test, build)
