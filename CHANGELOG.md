# Changelog

## [2.20.0] - 2026-12-30
- Proper update mechanism: release APKs are now signed with one
  permanent key, so a new version installs over the old app and
  data stays (one last uninstall is needed when moving from a
  debug-signed build to this one). The app checks GitHub Releases
  on start and from Settings > Check for updates, and offers the
  new APK download when a newer version exists. No user data is
  sent by the update check.
- Profile name + photo: Home top bar shows a round photo with
  "Hello," and your name (drawer header too). Name and photo are
  changed only from Settings > Profile; choosing a photo opens a
  crop screen (drag + pinch, circle frame) so the face fits the
  round avatar. Stored only on the phone; the name is included
  in JSON backups.
- Soft UI fixed to match its reel: white/off-white background,
  white extruded cards and buttons, clearly sunken form inputs,
  and orange only as a small accent (toggle, slider, progress,
  active state). Whichever colour theme is chosen, Soft UI stays
  white — no theme tint and no chocolate/brown. Dark mode is
  soft dark grey with white text.

## [2.19.0] - 2026-12-30
- New 15th UI style: Soft UI. Light grey background, extruded
  soft-shadow cards and buttons, inset inputs and search, and an
  orange accent on primary buttons, toggles, sliders, progress
  and selected chips. It is isolated in its own token file like
  every other style; Default and the other 14 styles, the 20
  colour themes and 20 fonts are unchanged.
- Release APK is a universal build again (all phones), not
  arm64-only.

## [2.18.2] - 2026-12-28
- UI style Restart now actually restarts the app: Android closes
  the process and auto-reopens on Home (PIN gate first if a PIN is
  set) with the new style applied, instead of only rebuilding the
  widget root in the same process.

## [2.18.1] - 2026-12-28
- Default UI style now restores the exact original pre-UI-styles
  look (plain seed colour scheme, preset shape only, Material 3
  component defaults, original liquid-glass tab bar, toast, drawer
  and round mic) instead of the refreshed style-engine look.
  The other 14 styles are unchanged and isolated.
- Font Default is the original Poppins font again; Theme Default
  remains the original Kharcha Teal preset.

## [2.18.0] - 2026-12-28

- UI styles rebuilt isolated: each of the 14 styles has its own
  complete design-token file (like separate CSS), only the chosen
  style applies, no conflict/override between styles.
- Invisible text fixed everywhere (incl. filter chips): every
  text/icon colour is contrast-checked (WCAG AA) against its
  surface for every style x theme x light/dark.
- Default option first in all three pickers: Theme Default
  (original), Font Default (system font), UI Style Default
  (original look). 15 UI style options total.

## [2.17.0] - 2026-12-28
### Changed
- The 14 UI styles now transform every component, not just colour:
  buttons, switches, checkboxes, radio, inputs, search, chips,
  cards, list tiles, dialogs, bottom sheets, drawer, tab bar,
  app bar, sliders, progress, toast, speed dial and mic all take
  the style's shape, border, elevation and shadow character
  (Flat no shadow, Neumorphism dual soft shadow, Glass translucent
  blur, Clay puffy, Skeuomorphism bevel, Brutalist square thick
  border, Bento boxed tiles, Retro OS grey bevel, Neubrutalism
  hard offset shadow, Aurora gradient glass, Spatial floating
  glass). Logic, flow and animations are unchanged; the 20 colour
  themes and 20 fonts still combine with every style. The style
  picker preview now shows real button/switch/chip components.

## [2.16.0] - 2026-12-27
- UI style picker in Settings: 14 styles (Flat, Material, Neumorphism,
  Glass morphism, Clay morphism, Skeuomorphism, Brutalist, Bento grid,
  Dark mode, Minimal mono, Retro OS, Neubrutalism, Aurora gradient,
  Spatial UI) with mini previews. Combines with the 20 colour themes
  and 20 fonts; picking a style shows a "Restart to apply this UI"
  popup and restarts the app root with the new style.

## [2.15.0] - 2026-12-27
### Added
- First-launch Terms and Conditions gate: scroll to the end to enable
  the single "I have read and agree" checkbox; Agree starts the app,
  Cancel exits. Acceptance is saved with a terms version.
### Changed
- All Hinglish UI text is now proper English across the app
  (voice entry especially); Hindi/Gujarati language options and
  Hinglish voice understanding are unchanged.
- Removed the Contact section from the Privacy Policy and Terms,
  and removed the developer name/email from the app UI.
### Fixed
- Draggable voice mic button can be dragged anywhere again
  (raw pointer handling, edge snap, position saved).

## [2.14.0] - 2026-12-27
### Changed
- Every bottom message in the app is now a proper animated toast:
  slides in from the top-right, auto-dismisses after a few seconds,
  with success / error / warning / info icon and colour, a progress
  bar, swipe-to-dismiss, a queue when several arrive together, and
  Undo where it existed before. Add, edit, delete and validation
  messages on all pages use the new toast.

## [2.13.0] - 2026-12-27
### Added — Mega update (All Features hub in the side menu)
1. Books — separate Personal / Home / Shop / Freelance ledgers
   (plus your own), switch the active book anytime
2. Trash — deleted entries go to trash first; restore or delete
   permanently, totals never count trashed entries
3. Bank statement import — duplicate rows are skipped, merchants
   are cleaned and auto-categorised, whole import can be undone
4. Encrypted backup — password-protected backup file, plus an
   auto-backup reminder (default every 7 days)
5. Forecast — projected balance / spending outlook
6. GST & tax — GST rate per entry, tax documents with ITC, and a
   CA/accountant CSV export for the financial year
7. Envelopes — assign money to envelopes per month, with rollover
8. Saved views — save search/tag/category filters for one-tap reuse
9. Subcategories — finer categories under each main category
10. Reconciliation — mark entries cleared against the bank
    statement and record real-vs-app balance checks
11. Travel books — trip ledger in another currency with exchange
    rate and budget
12. Debts — track loans/cards with APR and minimum payment
13. Month lock — lock a finished month so entries cannot be
    added or edited in it
14. Lakh format (₹1.25 L) and large-text display options
15. Widget & shortcuts — home widget now shows today + safe-to-
    spend with Add / Voice buttons (masked when balances are
    hidden or the app is PIN-locked), Quick Settings tile,
    voice / all-features app shortcuts, kharchabook:// deep links
    and share-text into quick-add
- Edit history is recorded for edited/trashed entries; per-person
  (udhaar) statement PDF export
- Database schema v8 and backup format v8 (older backups still
  restore; new tables are included in backup)

## [2.12.0] - 2026-12-26
### Added
- The voice mic button on Home is now draggable: slide it smoothly
  anywhere on the screen, it snaps to the nearest edge when you let
  go, never hides behind the bottom tab bar, and its position is
  saved for next time. Tap still opens voice entry

## [2.11.1] - 2026-12-26
### Fixed
- Voice entry showed a network / "no internet" error even with
  internet ON: offline-only was default ON and most phones have no
  offline pack for en-IN/hi-IN/gu-IN, so on-device recognition
  failed. Recognition now defaults to online; the toggle is
  "Offline pehle try karo" (prefer offline, default off), and if
  on-device recognition fails it auto-retries online once instead
  of showing a wrong internet message. The internet error now only
  appears for a real network failure on the online attempt
- Android manifest patch adds RECORD_AUDIO, INTERNET and the
  microphone feature independently, so INTERNET is never skipped

## [2.11.0] - 2026-12-26
### Added
- Voice entry: mic button on Home, speak in Hinglish / Hindi /
  Gujarati / English ("chai 40 aur auto 120", "salary mili 10000",
  "Rahul ko 500 udhaar diye") and entries are parsed on-device —
  amounts in digits or words (dhai sau = 250), category, type
  (expense / income / transfer / udhaar diya-liya-wapas), date and
  wallet. Preview cards with Edit / Delete / type change before
  Save All; nothing auto-saves. Typed quick-add uses the same parser.
- Offline-only toggle (default on), language chips, first-use mic
  disclosure; category corrections are learned in SQLite (schema v7)

## [2.10.1] - 2026-12-26
### Changed
- Removed the centre round Add circle from the bottom bar; the
  side Add speed-dial button (Expense / Income / Transfer) is back
  on Home, just above the Liquid Glass bar
- Bottom bar keeps 5 tabs: Home, History, Reports, Wallets, Settings

## [2.10.0] - 2026-12-26
### Added
- Wallets & Accounts is now a bottom tab (Home, History, centre
  Add, Reports, Wallets, Settings); it also stays in the sidebar
- Centre round Add button half above / half inside the Liquid
  Glass bar; tapping fans out Expense / Income / Transfer
### Removed
- Old side Add button on Home (replaced by the centre circle)

## [2.9.0] - 2026-12-26
### Fixed
- Sidebar modules (Udhaar, Split, Cards/EMI, Calendar, Templates,
  Wallets, Budgets, Goals, Reminders, Categories) now refresh
  immediately on add/edit/delete — no need to leave and re-enter
### Added
- Swipe left on every list item in all sidebar modules reveals
  View / Edit / Delete actions (3D style), with detail sheet,
  edit flow, 3D delete confirmation and undo

## [2.8.1] - 2026-12-25
### Fixed
- Add button lowered to just above the Liquid Glass tab bar
  (small gap, fully visible)
- Wallet + Payment mode merged into one clear field: 'Paid from'
  (expense) / 'Received in' (income) / 'From wallet' + 'To wallet'
  (transfer). Payment mode is derived from the wallet type and a
  scan auto-selects the matching wallet

## [2.8.0] - 2026-12-25
### Fixed — user-reported UI issues + professional Reports
- History swipe is now partial: swipe left reveals View / Edit /
  Delete on the right while the card stays visible (3D flip-in
  actions); swipe right or tap the card to close. View opens an
  animated transaction detail sheet
- Delete confirmation is a 3D flip-in dialog with glowing icon
- Add (speed-dial) button no longer hides behind the Liquid Glass
  tab bar; Scan option removed from the speed dial (Expense /
  Income / Transfer only; scanner stays inside the Add form)
- Save button pinned above the Android navigation bar in Add
  Transaction and Bill Review; every page checked — bottom content
  and buttons clear the glass tab bar and the phone nav bar
- Sidebar opens with a 3D animated swing (content scales/tilts,
  items stagger in), clear gradient header with balance, Settings +
  version pinned in the footer
- Reports rebuilt big-level: animated 3D summary cards, donut +
  category bars, income-vs-expense bars, daily trend line, top
  expenses, wallet split and insights
- Date-range filter (All / Today / This week / This month / Last 30
  days / Custom) in both Reports and History

## [2.7.0] - 2026-12-25
### Changed — Liquid Glass animated bottom tab bar (UI only)
- The bottom bar is now a floating frosted-glass pill (backdrop blur,
  translucent theme tint, bright top edge highlight, soft shadow);
  content scrolls underneath it
- The selected tab sits in a liquid glass bubble that slides to the
  next tab with an elastic overshoot, stretching horizontally and
  squashing vertically in proportion to the distance travelled, then
  settles; rapid taps redirect it mid-flight
- Press-scale dip + haptic tick on tap; selected icon/label emphasised
- Same four tabs (Home / History / Reports / Settings) and the same
  behaviour; drawer and speed-dial FAB unchanged (FAB lifted clear of
  the floating bar, tab lists padded so nothing hides behind it)
- Theme-aware across all 20 themes, light and dark; respects the
  phone's "disable animations" setting

## [2.6.0] - 2026-12-25
### Added — mobile UI patterns (swipe, skeleton, stepper, speed dial)
- History rows: swipe right to edit, swipe left to delete with
  confirm dialog and Undo snackbar (coloured Edit/Delete backgrounds)
- Skeleton shimmer placeholders on Home and History while data loads
  (no artificial delay; respects disable-animations setting)
- Goal creation is now a 3-step Stepper (name -> target -> optional
  deadline) with per-step validation and Back/Continue
- Home speed-dial FAB expands to Expense / Income / Transfer /
  Scan bill (scan opens the Add form straight into the scanner)
- All theme-aware across the 20 themes

## [2.5.1] - 2026-12-25
### Changed — domino PIN rebuilt as 3D scene
- White card, diagonal isometric domino tiles with digits, side/top
  thickness, ground track and shadows; pendulum ball strikes first tile
- Correct PIN: tiles turn green and topple flat in sequence
- Wrong PIN: tiles turn red, fall stops at second tile, "Wrong PIN"

## [2.5.0] - 2026-12-25
### Added — animated domino PIN entry
- The PIN unlock screen is now a domino keypad screen: the four PIN
  boxes stand like dominoes, and a correct PIN topples them one by
  one (left to right) before the app unlocks
- A wrong PIN starts the chain but stops at the second box — the
  boxes turn red, shake, stand back up and clear for another try;
  attempt counting and the 5-minute lockout are unchanged
- Round numeric keypad with fingerprint key (when enabled),
  backspace and haptic ticks; auto-submits on the 4th digit
- Settings -> PIN lock shows the same domino boxes while typing a
  new PIN, and they topple when a first PIN is saved
- Theme- and font-aware (all 20 themes), and respects the phone's
  "disable animations" accessibility setting

## [2.4.0] - 2026-12-24
### Added — hamburger side menu, Settings is only settings now
- Home (and every main tab) has a 3-line hamburger button at the
  top-left; the menu slides in from the left with the app name and
  total balance on top, then Home / History / Reports, every
  feature (Udhaar, Split, Cards/EMI/subscriptions/net worth,
  Calendar, Templates, Wallets, Budgets, Goals, Bill Reminders,
  Categories) and Settings at the bottom
- Bottom bar is unchanged (Home, History, Reports, Settings) and
  those four are in the side menu too; tapping one there switches
  the tab
- Settings now holds only settings (dark mode, theme, font,
  currency, language, hide balances, fingerprint, salary day,
  budget rollover, PIN, backup/restore, CSV export/import); the
  old More Features page and the feature entries inside Settings
  are gone — features live in the side menu

## [2.3.0] - 2026-12-24
### Added — scanner inside the Add form (every tab)
- Expense, Income and Transfer tabs each have a Scan button in the
  form. It opens the ML Kit document scanner (edge detection,
  auto-crop, straighten, shadow removal; gallery import on, so UPI
  screenshots can be picked too), OCRs the cleaned image and
  auto-fills that tab's form: amount, payee, date, category guess,
  payment mode (transfer: matching wallet becomes the To wallet).
  The tab never switches by itself — a received-money screenshot on
  the Expense tab fills the form and warns. Every field stays
  editable; nothing saves until Save is tapped, and duplicate /
  failed-payment confirmation now happens on Save
- Falls back to the plain camera when the document scanner is
  unavailable (non-Android / no Play services)
- Amount chips sit in one horizontal scrolling row under the amount
  field (best first), in the form and on the review screen — many
  amounts no longer push the form down or need page scrolling
### Removed — Paste-SMS drafts page
- The Paste SMS Drafts page, its More Features entry and the
  home-header scanner icon are gone; scanning lives in the Add form
  (the form's Attach bill / UPI screenshot button is unchanged)
- Screenshots shared from GPay/PhonePe/Paytm now open the review
  screen directly; if the app was PIN-locked they are held and
  offered for review after unlock, so no scan is lost

## [2.2.0] - 2026-12-24
### Changed — 20 real themes instead of 48 colour-only presets
- The 48 presets only changed hue, so every theme looked the same.
  Now 20 real themes: 10 design families x 2 colour variants
  (Clean White, Dark Premium, Neon, Paper Notebook, Colorful, Ocean,
  Sunset, Forest, Royal, Minimal Grey)
- Families differ in card radius/elevation/border, button shape,
  app-bar style, input style, density and background; Dark Premium
  and Neon stay dark in both modes; the rest have light + dark
- Theme picker shows a mini app mock (app bar, balance card, button)
  per theme; old colour-preset choices migrate to the nearest theme
### Added — 20 text designs (fonts), separate picker
- Settings -> Text design: 20 fonts previewed in English + Hindi +
  Gujarati, applied app-wide and remembered (also in backup)
- 11 fonts carry Devanagari and 5 carry Gujarati glyphs themselves;
  every font falls back to system Noto Sans Devanagari/Gujarati, so
  Hindi/Gujarati text always renders correctly
- Fonts load via google_fonts (downloaded once when online, then
  cached for offline use; system font until then)

## [2.1.2] - 2026-12-24
### Fixed — partial bank SMS was a dead end in Paste SMS
- Pasting only the tail of a bank SMS (payee UPI id + Ref + AvlBal,
  amount/debited line missing) showed an error and saved nothing
- Now the payee, reference and date are read from the partial text and
  the same dialog offers typing the amount + Expense/Income choice;
  the draft saves with the parsed payee/ref/date (ref also dedupes)
- Hint now says it plainly in Hindi + English: "poora SMS shuru se
  paste karo" / paste the full SMS from the start
- The AvlBal balance is still never taken as the transaction amount
- Full bank SMS in abbreviated form now parses too:
  "Rs.250.00 Dr. from A/C ... and Cr. to <upi-id>. Ref:... .
  AvlBal:Rs...(yyyy:MM:dd HH:mm:ss) ...-BOB" (and the Cr./Dr. credit
  variant) — amount, direction, payee from the UPI id, reference and
  date are read; the draft dedupes by reference

## [2.1.1] - 2026-12-24
### Added — every bill amount/date as tappable chips + label learning
- Bills differ per shop/customer, so the review screen now shows ALL
  amounts read from the bill as tappable chips with their label/context
  ("₹975.60 • Amount Payable by Due Date", "₹340.00 • Arrears", ...);
  one tap sets the amount. Utility-bill traps (arrears, after-due-date
  amount, charges) stay visible as chips but are never pre-selected
- Same for dates: bill date vs due date (even a future due date) shown
  as labelled chips; the bill/transaction date is pre-selected
- Label learning: the label of the amount you pick/confirm is remembered
  per merchant (UPI id > GSTIN > shop name, DB schema v6), so the next
  bill from the same merchant pre-selects the amount next to that label
  (e.g. "net payable" on a light bill)
- Amount/date candidates survive scan-draft save/restore and the Hindi
  OCR second pass (union of both passes); backup v6
- Parser tests: candidate labels/context, date candidates, learned-label
  re-pick, JSON round-trip with candidates

### Fixed — fingerprint unlock never showed / failed silently
- Root causes: biometric could be switched on with no PIN set (the prompt
  only exists on the PIN screen) and with no fingerprint enrolled;
  availability check used isDeviceSupported() (device credential, not
  fingerprint); authenticate used biometricOnly: false (diverts to device
  PIN/password, fails with no device lock); the prompt was fired from
  initState before the activity resumed; every error was swallowed
- Now: enabling biometric in Settings verifies PIN + enrolment and runs
  a real prompt before switching on; unlock checks enrolment first,
  uses biometricOnly: true (app PIN is the fallback), fires after first
  frame, guards against double prompts, and shows the failure reason on
  the PIN screen instead of failing silently
- Android patch verifies MainActivity is FlutterFragmentActivity (Kotlin
  and Java), adds fingerprint uses-feature, and forces compileSdk 37
  (ML Kit / image_picker requirement)

### Fixed — paste-SMS draft save appeared to do nothing
- Root causes: parse failure and duplicate drafts returned silently
  (no message, dialog closed, tapping again showed the same clipboard
  text); the parser also missed common SMS formats without a currency
  prefix ("debited by 500.00", "You paid 500 to Ramesh"), picked the
  balance amount, and read "payment received" as a debit
- Now: paste dialog is multiline, stays open with the reason on failure,
  and success/duplicate show a SnackBar; parser handles bare amounts,
  ignores balance amounts, and gets debit/credit direction right;
  approve/delete also confirm and refresh

### Fixed — real bill formats (Paytm receipt, cash memo, DGVCL bill)
- Paytm receipt ("Paid Successfully / ₹75 / To: DMART / UPI Ref No /
  04:56 PM, 22 Dec 2026"): app detected, time-first date parsed
- Handwritten cash memo: qty numbers are not amount candidates, fuzzy
  Total label (Tota1), OCR-confusable handwritten numbers (12OO),
  Total-heading proximity boost for the amount written underneath
- Electricity bill: Gujarati + transliterated payable labels
  (ચૂકવવાપાત્ર / chukavvapatra) outrank total bill amount; subsidy/
  charges/arrears are traps; payable = total - subsidy exact-difference
  arithmetic pre-selects the payable amount even when Gujarati labels
  cannot be read by on-device OCR
- Rotation retry: when OCR text is weak/garbled (upside-down or sideways
  photo), the image is rotated 180/90/270 degrees and re-OCR'd, keeping
  the best-parsing orientation

### Added — Indian bill-format corpus (label ladder + traps)
- Researched ~90 Indian bill/receipt issuer variants (electricity,
  gas, telecom, DMart/quick-commerce, UPI, credit card, insurance,
  IRCTC, hospital, school, society, Amazon/Flipkart, petrol, LPG...)
  and encoded the label system into the parser
- Amount ladder: Tier-1 payable/paid labels (total amount payable,
  amount to pay, grand total, total fare, final price, sale amount,
  कुल राशि / kul rashi, ચૂકવવાપાત્ર / chukavvapatra...) > Tier-2 bill
  totals > plain Total > Tier-3 components (subtotal, current charges,
  base/ticket fare)
- Decoys checked first and never pre-selected: minimum amount due,
  sum assured, security deposit, credit limit, outstanding, MRP,
  savings, after-due amount, arrears, previous balance/payment,
  advance paid, payment received, discount/concession/subsidy,
  late fee, next due, round off, rate/volume
- Amazon TOTAL row (tax first, payable last), billing-history section
  exclusion, Sold By merchant (seller, not marketplace)
- Date ladder: payment/transaction > receipt/booking/order >
  bill/invoice/statement > period > due/event/expiry/next-due;
  DD-MMM-YY format (07-FEB-25) added

### Added — 48 app themes
- 48 colour palette presets (seed colours), each generating light + dark
  Material 3 schemes via colorSchemeSeed, applied app-wide
- Theme picker in Settings with preview swatches (primary/secondary/
  tertiary + preview bar), tap to apply instantly, choice persisted and
  included in backup/restore
- Hardcoded-colour audit: theme-clashing colours (saved balance, budget
  progress, transfer amount, error surfaces) now use
  Theme.of(context).colorScheme; semantic income-green / expense-red /
  warning-amber and per-category identity colours are kept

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
