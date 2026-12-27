# Privacy Policy — KharchaBook

**Effective date:** 27 December 2026
**Developer:** Shivam Maurya, Surat, Gujarat, India
**Contact:** Shivam Maurya — _[add your contact email here before publishing]_

KharchaBook is an offline-first expense tracker. This policy explains, in
plain language, what data the app handles, where it stays, and the few
cases where data can leave your phone. Please read it fully before using
the app.

## 1. The short version

- **No account. No server. No ads. No tracking.**
- Your money data (transactions, wallets, budgets, goals, udhaar, splits,
  books, and everything else you enter) is stored **only on your phone**
  in a local SQLite database.
- We do **not** collect, sell, rent, or share your personal or financial
  data. We cannot see it — there is no KharchaBook server to send it to.
- Data leaves your phone **only when you choose**: when you share/export a
  backup, report, or file; when you use online voice recognition (see
  Section 4); or when a font or OCR model is downloaded once (Section 6).

## 2. Data stored on your device

Everything you enter stays in the app's private storage on your phone:

- Transactions (income, expenses, transfers), wallets and balances
- Budgets, goals, bill reminders, recurring entries and templates
- Udhaar (lent/borrowed) records, split-expense groups and people names
  you type in
- Cards/EMI/subscription details you enter, books, travel books, debts,
  envelopes, saved views, merchant rules and learned categories
- Bill/receipt photos and attachments you add
- App settings (theme, font, language, currency, salary day, etc.)
- Your PIN — stored only as a **salted hash**, never as plain text

This data is not uploaded anywhere by the app. If you uninstall the app
without making a backup, this data is deleted with the app.

## 3. No account, no analytics, no advertising

- KharchaBook does not ask you to create an account or sign in.
- The app contains **no advertising SDKs, no analytics SDKs, and no
  third-party trackers**.
- We do not build a profile of you and we do not sell data to anyone.

## 4. Voice entry and the microphone

Voice entry is optional and starts only when you tap the mic button.

- The app asks for microphone permission only for voice entry. Audio is
  **not recorded to a file and not saved** by KharchaBook.
- Speech is converted to text by your phone's speech-recognition service
  (on Android, usually Google's recognizer):
  - **Online recognition (default):** your spoken audio may be sent to
    Google's speech service over the internet so it can be converted to
    text. That processing is governed by Google's own privacy policy,
    not by us. We never receive the audio or the transcript on any
    server.
  - **"Offline pehle try karo" (try offline first):** if you turn this
    on and your phone has an offline language pack, recognition happens
    on the phone and audio does not leave the device. If no offline
    pack is available, the app tells you and automatically tries online
    recognition instead.
- The recognised text is parsed **on your phone** to prepare entries,
  and nothing is saved until you review the preview and tap Save.
- You can deny the microphone permission and still use every other
  feature, including typing entries in the quick-add box.

## 5. Bill scanning and photos (OCR)

- When you scan a bill or attach a UPI screenshot, the photo is read
  **on your phone** using Google ML Kit on-device text recognition.
  The image is not uploaded to us or to any KharchaBook server.
- Scanned/attached photos are stored in the app's private storage on
  your phone, attached to the entry you save. Deleting the entry (and
  emptying Trash) removes its attachment.
- Photos shared into KharchaBook from other apps are processed the same
  way, on-device.
- The first time you use scanning, Google Play services may download
  the ML Kit model to your phone; after that it works offline.

## 6. Internet use

KharchaBook works fully offline for tracking. The internet permission is
used only for:

1. **Online voice recognition** (Section 4), when you use it.
2. **Font download:** the 20 text designs use Google Fonts. A font is
   downloaded once when you pick it, then cached and used offline.
   Google may receive your IP address and basic device information as
   part of that download, under Google's privacy policy.
3. **ML Kit model download** by Google Play services (Section 5).

No financial data is ever sent over the internet by the app.

## 7. Fingerprint / biometric unlock

- Biometric unlock is optional and works through your phone's own
  biometric system (Android BiometricPrompt).
- Your fingerprint/face data **never leaves your phone and is never
  seen, stored, or transmitted by KharchaBook**. The app only receives
  a yes/no result from Android.
- Your PIN remains as a fallback and is stored only as a salted hash.

## 8. Notifications

- Bill reminders, budget alerts, and backup reminders are **local
  notifications** generated on your phone. No notification server is
  involved and no data is sent anywhere.
- You can deny the notification permission; reminders will simply not
  be shown.

## 9. Backup, export, and sharing — always your choice

- Backup (JSON), encrypted backup, CSV/PDF export, per-person
  statements, and household sharing files are created **only when you
  tap** those options, and are handed to Android's share sheet or file
  picker so **you** choose where they go (your Drive, WhatsApp, email,
  Files, etc.).
- Once you share a file to another app or person, that copy is under
  your control and that app's/person's handling — we cannot recall it.
  Share backups only with people/apps you trust.
- **Encrypted backup** is protected by a password you set. We do not
  know your password and cannot recover an encrypted backup if you
  forget it.
- Importing a bank statement, CSV, or backup file reads the file you
  pick, on your phone only.

## 10. Home-screen widget, shortcuts, and Quick Settings tile

- The widget shows today's expense / safe-to-spend from your local
  data, on your home screen only. Amounts are masked when balances are
  hidden or the app is PIN-locked.
- App shortcuts, the Quick Settings tile, and deep links
  (`kharchabook://add`, `kharchabook://voice`) only open screens inside
  the app; they send no data anywhere.

## 11. Permissions the app may ask for

| Permission | Why it is needed | Optional? |
| --- | --- | --- |
| Microphone (`RECORD_AUDIO`) | Voice entry only | Yes — deny and type instead |
| Internet (`INTERNET`) | Online voice recognition, one-time font/OCR model download | App works offline without it for tracking |
| Notifications (`POST_NOTIFICATIONS`) | Bill/budget/backup reminders | Yes |
| Run at startup (`RECEIVE_BOOT_COMPLETED`) | Re-schedule local reminders after phone restart | Automatic, no data use |
| Biometric (`USE_BIOMETRIC` / `USE_FINGERPRINT`) | Fingerprint unlock on the PIN screen | Yes — PIN always works |
| Camera / photos (via system picker & ML Kit scanner) | Scan bills, attach receipt photos | Yes — only when you tap Scan/Attach |

KharchaBook does **not** ask for contacts, SMS, call logs, location, or
broad storage access. Files and photos are accessed only through the
system picker, one file/photo at a time, chosen by you.

## 12. Children

KharchaBook is a general-purpose finance tracker and is not directed at
children. We do not knowingly collect data from anyone — the app
collects no data at all on any server.

## 13. Your control over your data

Because everything is on your phone, you are in full control:

- Edit or delete any entry, wallet, or record at any time.
- Export or back up your data whenever you like.
- Delete everything by clearing the app's storage in Android Settings,
  or by uninstalling the app.
- There is no account to delete and no server copy to request removal
  of, because none exists.

## 14. Security

- Data is kept in the app's private (sandboxed) storage on Android.
- PIN is stored as a salted hash, with attempt lockout.
- Optional fingerprint unlock and hide-balances are available.
- Encrypted backups use password-based encryption (PBKDF2 key
  derivation with authenticated encryption).
- No system is perfectly secure: keep your phone locked, keep backups
  in a safe place, and use a strong backup password.

## 15. Changes to this policy

If this policy changes, the updated version will be published with the
app (in Settings → Privacy Policy and in the project repository) with a
new effective date. Material changes will be noted in the app's
changelog/release notes.

## 16. Contact

Questions about this policy or the app:

**Shivam Maurya** (developer), Surat, Gujarat, India
Email: _[add your contact email here before publishing]_
GitHub: https://github.com/shivam-maurya-dev/kharchabook

---

_KharchaBook is a personal expense-tracking tool. It does not provide
banking, lending, payment, tax, or investment services or advice._
