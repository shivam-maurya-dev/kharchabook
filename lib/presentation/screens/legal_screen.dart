import 'package:flutter/material.dart';
import '../widgets/swipe_actions.dart';

/// Privacy Policy + Terms and Conditions, shown in full inside the app
/// (Settings → Privacy Policy / Terms and Conditions).
///
/// IMPORTANT: keep these texts in sync with PRIVACY_POLICY.md and
/// TERMS.md in the repository root — the .md files are the publishable
/// copies (e.g. for a Play Store listing URL), this screen is the
/// in-app copy. Both must always say the same thing.

class _Section {
  final String title;
  final String body;
  const _Section(this.title, this.body);
}

class _LegalDoc {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<_Section> sections;
  final List<IconData> sectionIcons;
  const _LegalDoc(this.title, this.subtitle, this.icon, this.sections,
      this.sectionIcons);
}

const _privacy = _LegalDoc(
  'Privacy Policy',
  'Effective 27 December 2026',
  Icons.privacy_tip_outlined,
  [
    _Section('1. The short version',
        '• No account. No server. No ads. No tracking.\n'
        '• Your money data (transactions, wallets, budgets, goals, lent/borrowed records, splits, books, and everything else you enter) is stored only on your phone in a local SQLite database.\n'
        '• We do not collect, sell, rent, or share your personal or financial data. We cannot see it — there is no KharchaBook server to send it to.\n'
        '• Data leaves your phone only when you choose: when you share/export a backup, report, or file; when you use online voice recognition (Section 4); or when a font or OCR model is downloaded once (Section 6).'),
    _Section('2. Data stored on your device',
        'Everything you enter stays in the app\'s private storage on your phone: transactions, wallets and balances; budgets, goals, bill reminders, recurring entries and templates; lent/borrowed records, split-expense groups and people names you type in; cards/EMI/subscription details you enter, books, travel books, debts, envelopes, saved views, merchant rules and learned categories; bill/receipt photos and attachments you add; app settings (theme, font, language, currency, salary day, etc.); and your PIN — stored only as a salted hash, never as plain text.\n\n'
        'This data is not uploaded anywhere by the app. If you uninstall the app without making a backup, this data is deleted with the app.'),
    _Section('3. No account, no analytics, no advertising',
        'KharchaBook does not ask you to create an account or sign in. The app contains no advertising SDKs, no analytics SDKs, and no third-party trackers. We do not build a profile of you and we do not sell data to anyone.'),
    _Section('4. Voice entry and the microphone',
        'Voice entry is optional and starts only when you tap the mic button. The app asks for microphone permission only for voice entry. Audio is not recorded to a file and not saved by KharchaBook.\n\n'
        'Speech is converted to text by your phone\'s speech-recognition service (on Android, usually Google\'s recognizer):\n'
        '• Online recognition (default): your spoken audio may be sent to Google\'s speech service over the internet so it can be converted to text. That processing is governed by Google\'s own privacy policy, not by us. We never receive the audio or the transcript on any server.\n'
        '• "Try offline first": if you turn this on and your phone has an offline language pack, recognition happens on the phone and audio does not leave the device. If no offline pack is available, the app tells you and automatically tries online recognition instead.\n\n'
        'The recognised text is parsed on your phone to prepare entries, and nothing is saved until you review the preview and tap Save. You can deny the microphone permission and still use every other feature, including typing entries in the quick-add box.'),
    _Section('5. Bill scanning and photos (OCR)',
        'When you scan a bill or attach a UPI screenshot, the photo is read on your phone using Google ML Kit on-device text recognition. The image is not uploaded to us or to any KharchaBook server.\n\n'
        'Scanned/attached photos are stored in the app\'s private storage on your phone, attached to the entry you save. Deleting the entry (and emptying Trash) removes its attachment. Photos shared into KharchaBook from other apps are processed the same way, on-device. The first time you use scanning, Google Play services may download the ML Kit model to your phone; after that it works offline.'),
    _Section('6. Internet use',
        'KharchaBook works fully offline for tracking. The internet permission is used only for:\n'
        '1. Online voice recognition (Section 4), when you use it.\n'
        '2. Font download: the 20 text designs use Google Fonts. A font is downloaded once when you pick it, then cached and used offline. Google may receive your IP address and basic device information as part of that download, under Google\'s privacy policy.\n'
        '3. ML Kit model download by Google Play services (Section 5).\n\n'
        'No financial data is ever sent over the internet by the app.'),
    _Section('7. Fingerprint / biometric unlock',
        'Biometric unlock is optional and works through your phone\'s own biometric system (Android BiometricPrompt). Your fingerprint/face data never leaves your phone and is never seen, stored, or transmitted by KharchaBook. The app only receives a yes/no result from Android. Your PIN remains as a fallback and is stored only as a salted hash.'),
    _Section('8. Notifications',
        'Bill reminders, budget alerts, and backup reminders are local notifications generated on your phone. No notification server is involved and no data is sent anywhere. You can deny the notification permission; reminders will simply not be shown.'),
    _Section('9. Backup, export, and sharing — always your choice',
        'Backup (JSON), encrypted backup, CSV/PDF export, per-person statements, and household sharing files are created only when you tap those options, and are handed to Android\'s share sheet or file picker so you choose where they go (your Drive, WhatsApp, email, Files, etc.).\n\n'
        'Once you share a file to another app or person, that copy is under your control and that app\'s/person\'s handling — we cannot recall it. Share backups only with people/apps you trust.\n\n'
        'Encrypted backup is protected by a password you set. We do not know your password and cannot recover an encrypted backup if you forget it. Importing a bank statement, CSV, or backup file reads the file you pick, on your phone only.'),
    _Section('10. Home-screen widget, shortcuts, and Quick Settings tile',
        'The widget shows today\'s expense / safe-to-spend from your local data, on your home screen only. Amounts are masked when balances are hidden or the app is PIN-locked. App shortcuts, the Quick Settings tile, and deep links (kharchabook://add, kharchabook://voice) only open screens inside the app; they send no data anywhere.'),
    _Section('11. Permissions the app may ask for',
        '• Microphone (RECORD_AUDIO) — voice entry only. Optional: deny and type instead.\n'
        '• Internet (INTERNET) — online voice recognition, one-time font/OCR model download. Tracking works offline without it.\n'
        '• Notifications (POST_NOTIFICATIONS) — bill/budget/backup reminders. Optional.\n'
        '• Run at startup (RECEIVE_BOOT_COMPLETED) — re-schedule local reminders after phone restart. No data use.\n'
        '• Biometric (USE_BIOMETRIC / USE_FINGERPRINT) — fingerprint unlock on the PIN screen. Optional: PIN always works.\n'
        '• Camera / photos (via system picker & ML Kit scanner) — scan bills, attach receipt photos. Only when you tap Scan/Attach.\n\n'
        'KharchaBook does not ask for contacts, SMS, call logs, location, or broad storage access. Files and photos are accessed only through the system picker, one file/photo at a time, chosen by you.'),
    _Section('12. Children',
        'KharchaBook is a general-purpose finance tracker and is not directed at children. We do not knowingly collect data from anyone — the app collects no data at all on any server.'),
    _Section('13. Your control over your data',
        'Because everything is on your phone, you are in full control: edit or delete any entry, wallet, or record at any time; export or back up your data whenever you like; delete everything by clearing the app\'s storage in Android Settings, or by uninstalling the app. There is no account to delete and no server copy to request removal of, because none exists.'),
    _Section('14. Security',
        'Data is kept in the app\'s private (sandboxed) storage on Android. PIN is stored as a salted hash, with attempt lockout. Optional fingerprint unlock and hide-balances are available. Encrypted backups use password-based encryption (PBKDF2 key derivation with authenticated encryption). No system is perfectly secure: keep your phone locked, keep backups in a safe place, and use a strong backup password.'),
    _Section('15. Changes to this policy',
        'If this policy changes, the updated version will be published with the app (in Settings → Privacy Policy and in the project repository) with a new effective date. Material changes will be noted in the app\'s changelog/release notes.'),
  ],
  [
    Icons.lock_outline,
    Icons.storage_outlined,
    Icons.block_outlined,
    Icons.mic_outlined,
    Icons.document_scanner_outlined,
    Icons.wifi_outlined,
    Icons.fingerprint,
    Icons.notifications_outlined,
    Icons.backup_outlined,
    Icons.widgets_outlined,
    Icons.admin_panel_settings_outlined,
    Icons.child_care_outlined,
    Icons.tune_outlined,
    Icons.shield_outlined,
    Icons.update_outlined,
  ],
);

const _terms = _LegalDoc(
  'Terms and Conditions',
  'Effective 27 December 2026',
  Icons.description_outlined,
  [
    _Section('Agreement',
        'By installing or using KharchaBook ("the app"), you agree to these Terms and Conditions. If you do not agree, please do not use the app.'),
    _Section('1. What KharchaBook is',
        'KharchaBook is an offline-first personal expense-tracking tool. It helps you record income, expenses, budgets, goals, lent/borrowed records, splits, and similar personal records on your own phone.\n\n'
        'KharchaBook is not a bank, wallet, payment service, lender, accounting firm, or tax/investment adviser. The app does not hold, move, lend, or invest your money, and it does not connect to your bank accounts.'),
    _Section('2. No financial, tax, or legal advice',
        'Reports, forecasts, safe-to-spend figures, insights, debt-planner calculations, GST summaries, and any other numbers shown by the app are estimates based only on the data you entered. They are for your personal information only.\n\n'
        'Nothing in the app is financial, tax, accounting, investment, or legal advice. For such matters, consult a qualified professional (for example, your CA for GST/tax filing). GST rates and tax figures in the app are editable defaults; you are responsible for checking the correct rate and for your own filings.'),
    _Section('3. Your data, your responsibility',
        'All data is stored only on your phone (see the Privacy Policy). There is no account and no server copy.\n\n'
        'Backups are your responsibility. If your phone is lost, damaged, reset, or the app is uninstalled without a backup, your data cannot be recovered by us — we never had it. If you set a password on an encrypted backup, keep it safe. We cannot recover or reset it.\n\n'
        'You are responsible for the accuracy of the entries you make, including amounts read by bill scanning or voice entry. Always check the preview before saving; scanning and speech recognition can make mistakes. When you share/export a backup, report, or statement, you choose the destination and are responsible for who receives it.'),
    _Section('4. Licence to use the app',
        'KharchaBook is proprietary software, Copyright (c) 2026. All Rights Reserved — see the LICENSE file in the project repository.\n\n'
        'You may install and use the official release of the app for your personal use. You may not: copy, modify, distribute, sell, or share the app or its source code; reverse engineer, decompile, or extract the code/design; use the code or design to train AI models, or give it to any AI tool to recreate/clone the app; or remove or alter the licence or copyright notices — except with the prior written permission of the developer. Unauthorised use may result in legal action.'),
    _Section('5. Acceptable use',
        'You agree to use the app only for lawful personal record-keeping. You must not use the app to store or share unlawful content, or to misrepresent records to any person or authority. Records you create are your own statements; the app does not verify them.'),
    _Section('6. Voice, scanning, and third-party services',
        'Voice entry uses your phone\'s speech-recognition service. In online mode, audio may be processed by Google under Google\'s terms and privacy policy (see Privacy Policy, Section 4). Recognition accuracy is not guaranteed.\n\n'
        'Bill scanning uses on-device ML Kit text recognition; results may contain errors — review before saving. Fonts (Google Fonts) and OCR models may be downloaded once from Google services when you use those features. Links opened from the app (for example UPI settle links or WhatsApp share) hand over to those apps; their terms apply there. KharchaBook does not process payments.'),
    _Section('7. Availability and updates',
        'The app is provided as-is and may be updated, changed, or discontinued at any time. Features may change between versions. Keep your own backups before updating. We do not guarantee that the app will always be available or error-free.'),
    _Section('8. Disclaimer of warranties',
        'To the maximum extent permitted by law, KharchaBook is provided "AS IS" and "AS WITH ALL FAULTS", without warranties of any kind, express or implied, including fitness for a particular purpose and accuracy of calculations, scanning, or speech recognition.'),
    _Section('9. Limitation of liability',
        'To the maximum extent permitted by law, the developer shall not be liable for any loss or damage arising from use of, or inability to use, the app — including lost data, missed reminders, wrong entries, calculation or recognition errors, or decisions taken based on figures shown by the app. Your sole remedy for dissatisfaction with the app is to stop using it and uninstall it.\n\n'
        'Nothing in these terms limits liability that cannot be limited under applicable Indian law.'),
    _Section('10. Privacy',
        'Your use of the app is also governed by the Privacy Policy (Settings → Privacy Policy), which explains that your data stays on your phone and when anything can leave it.'),
    _Section('11. Changes to these terms',
        'These terms may be updated with a new effective date, published in the app (Settings → Terms and Conditions) and in the project repository. Continuing to use the app after an update means you accept the updated terms.'),
    _Section('12. Governing law',
        'These terms are governed by the laws of India. Any dispute shall be subject to the jurisdiction of the courts of Surat, Gujarat, India.'),
  ],
  [
    Icons.handshake_outlined,
    Icons.info_outline,
    Icons.account_balance_outlined,
    Icons.folder_outlined,
    Icons.copyright_outlined,
    Icons.rule_outlined,
    Icons.record_voice_over_outlined,
    Icons.cloud_off_outlined,
    Icons.warning_amber_outlined,
    Icons.gavel_outlined,
    Icons.privacy_tip_outlined,
    Icons.update_outlined,
    Icons.balance_outlined,
  ],
);

/// Settings → Privacy Policy.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});
  @override
  Widget build(BuildContext context) => const _LegalScreen(doc: _privacy);
}

/// Settings → Terms and Conditions.
class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});
  @override
  Widget build(BuildContext context) => const _LegalScreen(doc: _terms);
}

class _LegalScreen extends StatelessWidget {
  final _LegalDoc doc;
  const _LegalScreen({required this.doc});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(doc.title)),
      body: _LegalDocView(doc: doc),
    );
  }
}

/// Scrollable legal document: animated gradient hero + staggered
/// section cards. Shared by Settings screens and the first-launch
/// Terms gate (which passes its own [controller] to detect the end).
class _LegalDocView extends StatelessWidget {
  final _LegalDoc doc;
  final ScrollController? controller;
  const _LegalDocView({required this.doc, this.controller});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return ListView(
        controller: controller,
        physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics()),
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, bottomClearance(context)),
        children: [
          // Animated gradient hero.
          Appear(
            index: 0,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [scheme.primary, scheme.tertiary],
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(doc.icon, size: 36, color: scheme.onPrimary),
                  const SizedBox(height: 12),
                  Text(doc.title,
                      style: text.headlineSmall?.copyWith(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(doc.subtitle,
                      style: text.bodyMedium
                          ?.copyWith(color: scheme.onPrimary)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Full text, section by section, staggered entrance.
          for (var i = 0; i < doc.sections.length; i++)
            Appear(
              index: i + 1,
              child: Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(doc.sectionIcons[i % doc.sectionIcons.length],
                              size: 18,
                              color: scheme.onPrimaryContainer),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(doc.sections[i].title,
                              style: text.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold)),
                        ),
                      ]),
                      const SizedBox(height: 10),
                      SelectableText(doc.sections[i].body,
                          style: text.bodyMedium?.copyWith(height: 1.45)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
  }
}

/// First-launch gate: Terms and Conditions only. The single checkbox
/// stays disabled until the user has scrolled to the very end;
/// Agree stays disabled until the box is ticked. Cancel exits.
class TermsGateScreen extends StatefulWidget {
  final VoidCallback onAgree;
  final VoidCallback onCancel;
  const TermsGateScreen(
      {super.key, required this.onAgree, required this.onCancel});

  @override
  State<TermsGateScreen> createState() => _TermsGateScreenState();
}

class _TermsGateScreenState extends State<TermsGateScreen> {
  final _scroll = ScrollController();
  bool _reachedEnd = false;
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_checkEnd);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkEnd());
  }

  void _checkEnd() {
    if (!_scroll.hasClients || _reachedEnd) return;
    final pos = _scroll.position;
    // No scrolling needed (short screen content fits) also counts.
    if (pos.maxScrollExtent <= 0 || pos.pixels >= pos.maxScrollExtent - 24) {
      setState(() => _reachedEnd = true);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Terms and Conditions'),
      ),
      body: Column(children: [
        Expanded(child: _LegalDocView(doc: _terms, controller: _scroll)),
        SafeArea(
          top: false,
          child: Material(
            color: scheme.surface,
            elevation: 8,
            child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 300),
                child: _reachedEnd
                    ? const SizedBox.shrink(key: ValueKey('done'))
                    : Padding(
                        key: const ValueKey('hint'),
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.arrow_downward,
                                  size: 16, color: scheme.primary),
                              const SizedBox(width: 6),
                              Text('Please scroll to the end to continue',
                                  style: TextStyle(color: scheme.primary)),
                            ]),
                      ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _checked,
                onChanged: _reachedEnd
                    ? (v) => setState(() => _checked = v ?? false)
                    : null,
                title: const Text(
                    'I have read and agree to the Terms and Conditions'),
              ),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: widget.onCancel,
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _checked ? widget.onAgree : null,
                    child: const Text('Agree'),
                  ),
                ),
              ]),
            ]),
            ),
          ),
        ),
      ]),
    );
  }
}
