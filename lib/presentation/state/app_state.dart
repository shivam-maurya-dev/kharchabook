import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import '../../core/app_strings.dart';
import '../../core/app_fonts.dart';
import '../../core/app_theme.dart';
import '../../core/ui_style.dart';
import '../../core/calculations.dart';
import '../../core/currency.dart';
import '../../core/bill_parser.dart';
import '../../core/feature_logic.dart';
import '../../core/mega_logic.dart';
import '../../core/voice_parser.dart';
import '../../data/db_helper.dart';
import '../../data/notification_service.dart';
import '../../data/profile_service.dart';
import '../../data/settings_service.dart';
import '../../domain/budget.dart';
import '../../domain/goal.dart';
import '../../domain/reminder.dart';
import '../../domain/transaction.dart';
import '../../domain/wallet.dart';

class AppState extends ChangeNotifier {
  final _db = DbHelper.instance;
  bool loading = true;
  String? error;
  bool darkMode = false;
  String themePresetId = 'default';
  ThemePreset get themePreset => AppTheme.presetById(themePresetId);
  String fontId = AppFonts.defaultChoice.id;
  FontChoice get font => AppFonts.byId(fontId);
  String uiStyleId = UiStyles.byId(null).id;
  UiStyle get uiStyle => UiStyles.byId(uiStyleId);
  AppCurrency currency = currencies.first;
  String language = 'en';
  /// Non-trashed transactions, all books. Every existing screen and
  /// calculation reads this, so trashed entries never affect totals.
  List<Txn> txns = [];

  /// Trashed transactions (deletedAt set), kept for restore/permanent
  /// delete and so backups can include them.
  List<Txn> trashedTxns = [];

  // ---- v2.13 mega settings (persisted via SettingsService) ----
  String activeBook = 'Personal';
  bool lakhFormat = false;
  bool largeText = false;
  int autoBackupDays = 7;
  String lastBackupAt = '';

  /// Transactions in the active book. Legacy rows with an empty book
  /// count as Personal.
  List<Txn> get activeTxns => txns
      .where((t) =>
          t.book == activeBook ||
          (activeBook == 'Personal' && t.book.isEmpty))
      .toList();

  /// What book-aware screens should show (active book, not trashed).
  List<Txn> get visibleTxns => activeTxns;

  /// Everything, for backup: live + trashed.
  List<Txn> get backupTxns => [...txns, ...trashedTxns];

  double get todayExpense {
    final today = DateTime(now.year, now.month, now.day);
    return txns
        .where((t) =>
            t.type == TxnType.expense &&
            !t.date.isBefore(today) &&
            t.date.isBefore(today.add(const Duration(days: 1))))
        .fold(0.0, (s, t) => s + t.amount);
  }
  List<Wallet> wallets = [];
  /// Payment mode is derived from the chosen wallet's type (Cash/Bank/
  /// UPI/Card) — one 'Paid from' field, no separate payment-mode field.
  String paymentModeForWallet(String name) {
    for (final w in wallets) {
      if (w.name == name) return w.type;
    }
    return const ['Cash', 'UPI', 'Card', 'Bank'].contains(name) ? name : 'Cash';
  }

  /// Wallet matching a scanned payment mode (by type or name), if any.
  String? walletForPaymentMode(String mode) {
    for (final w in wallets) {
      if (w.type == mode || w.name == mode) return w.name;
    }
    return null;
  }
  List<Budget> budgets = [];
  List<SavingsGoal> goals = [];
  List<BillReminder> reminders = [];
  List<String> customCategories = [];
  bool hideBalances = false;
  bool biometric = false;

  /// User profile shown on Home / drawer, set only from Settings.
  String profileName = '';
  String? profilePhotoPath;
  int salaryDay = 1;
  bool budgetRollover = false;
  Map<String, List<Map<String, Object?>>> features = {};

  AppStrings get strings => AppStrings(language);
  String t(String key) => strings.t(key);
  String money(double v) => hideBalances ? '₹ ••••' : moneyRaw(v);

  /// Money without the hide-balances mask. Uses Indian lakh/crore
  /// short format (₹1.25 L) when the lakh-format setting is on.
  String moneyRaw(double v) => lakhFormat
      ? MegaLogic.lakhFormat(v, symbol: currency.symbol)
      : formatMoney(v, currency);
  DateTime get now => DateTime.now();
  ({DateTime start, DateTime end}) get period =>
      FeatureLogic.period(now, salaryDay);
  List<Txn> get thisMonth => txns
      .where((t) => !t.date.isBefore(period.start) && t.date.isBefore(period.end))
      .toList();
  double get overallBudgetLimit {
    final b = budgets.where((b) =>
        b.category == 'Overall' && b.month == period.start.month && b.year == period.start.year);
    return b.isEmpty ? 0 : b.first.limit;
  }
  double get rollover {
    if (!budgetRollover || overallBudgetLimit <= 0) return 0;
    final prevStart = DateTime(period.start.year, period.start.month - 1, period.start.day);
    final prev = txns.where((t) => !t.date.isBefore(prevStart) && t.date.isBefore(period.start)).toList();
    return FeatureLogic.rolloverAmount(
        overallBudgetLimit, Calculations.totalExpense(prev));
  }
  double get safeToSpend => overallBudgetLimit <= 0
      ? 0
      : FeatureLogic.safeToSpendPerDay(
          budget: overallBudgetLimit, spent: monthExpense, now: now,
          periodEnd: period.end, rollover: rollover);
  double get monthIncome => Calculations.totalIncome(thisMonth);
  double get monthExpense => Calculations.totalExpense(thisMonth);
  double get monthBalance => monthIncome - monthExpense;
  double get totalBalance =>
      wallets.fold(0.0, (s, w) => s + Calculations.walletBalance(w, txns));
  List<BillReminder> get upcomingBills =>
      reminders.where((r) => !r.isPaid).toList();

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      darkMode = await SettingsService.darkMode();
      final savedTheme = await SettingsService.themePresetId();
      themePresetId =
          savedTheme == 'default' ? 'default' : AppTheme.presetById(savedTheme).id;
      fontId = AppFonts.byId(await SettingsService.fontId()).id;
      uiStyleId = UiStyles.byId(await SettingsService.uiStyleId()).id;
      currency = currencyByCode(await SettingsService.currencyCode());
      language = await SettingsService.languageCode();
      hideBalances = await SettingsService.hideBalances();
      biometric = await SettingsService.biometric();
      salaryDay = await SettingsService.salaryDay();
      budgetRollover = await SettingsService.budgetRollover();
      activeBook = await SettingsService.activeBook();
      lakhFormat = await SettingsService.lakhFormat();
      largeText = await SettingsService.largeText();
      autoBackupDays = await SettingsService.autoBackupDays();
      lastBackupAt = await SettingsService.lastBackupAt();
      profileName = await ProfileService.name();
      profilePhotoPath = await ProfileService.photoPath();
      await _reload();
      await _autoPostRecurring();
      // Non-blocking: notification permission/init must never delay or break startup.
      NotificationService.instance.rescheduleAll(reminders, money).catchError((e) => debugPrint('notif: $e'));
    } catch (e) {
      error = 'Could not load your data. Please restart the app.\n$e';
      debugPrint('AppState.load failed: $e');
    }
    loading = false;
    notifyListeners();
  }

  void _partitionTxns(List<Txn> all) {
    txns = all.where((t) => t.deletedAt.isEmpty).toList();
    trashedTxns = all.where((t) => t.deletedAt.isNotEmpty).toList();
  }

  Future<void> _reload() async {
    _partitionTxns(await _db.allTxns());
    wallets = await _db.allWallets();
    budgets = await _db.allBudgets();
    goals = await _db.allGoals();
    reminders = await _db.allReminders();
    customCategories = await _db.customCategories();
    features = {
      for (final t in DbHelper.featureTables) t: await _db.rows(t),
    };
  }

  /// Auto-posts missed occurrences of recurring transactions on app start.
  /// Each generated copy is a normal (non-recurring) entry linked to its
  /// template via recurringParentId, so it is never posted twice.
  Future<int> _autoPostRecurring() async {
    final today = DateTime(now.year, now.month, now.day);
    final existing = <String>{
      // Trashed auto-posted copies still count, so trashing one does
      // not make it re-post on next start.
      for (final t in [...txns, ...trashedTxns])
        if (t.recurringParentId != null)
          '${t.recurringParentId}@${t.date.year}-${t.date.month}-${t.date.day}',
    };
    final generated = <Txn>[];
    for (final template in txns.where((t) => t.isRecurring && t.id != null)) {
      var cursor = template.date;
      for (var i = 0; i < 366; i++) {
        final next = template.nextDueFrom(cursor);
        if (next == null) break;
        cursor = next;
        final day = DateTime(next.year, next.month, next.day);
        if (day.isAfter(today)) break;
        final key = '${template.id}@${day.year}-${day.month}-${day.day}';
        if (existing.contains(key)) continue;
        existing.add(key);
        generated.add(template.copyWith(
          date: next,
          isRecurring: false,
          recurrence: 'none',
          recurringParentId: template.id,
          note: template.note.isEmpty
              ? 'Auto (${template.recurrence})'
              : '${template.note} (auto)',
        ));
      }
    }
    // copyWith keeps id when null is passed, so rebuild without id:
    final toInsert = generated
        .map((t) => Txn(
              amount: t.amount,
              category: t.category,
              type: t.type,
              date: t.date,
              note: t.note,
              paymentMode: t.paymentMode,
              wallet: t.wallet,
              toWallet: t.toWallet,
              attachmentPath: t.attachmentPath,
              recurringParentId: t.recurringParentId,
              payee: t.payee,
              tags: t.tags,
              source: t.source,
              book: t.book,
              subcategory: t.subcategory,
              gstRate: t.gstRate,
            ))
        .toList();
    if (toInsert.isNotEmpty) {
      await _db.insertTxns(toInsert);
      _partitionTxns(await _db.allTxns());
    }
    return toInsert.length;
  }

  Future<void> refresh() async {
    try {
      await _reload();
      error = null;
    } catch (e) {
      error = 'Could not refresh data.\n$e';
    }
    notifyListeners();
  }

  Future<void> setDarkMode(bool v) async {
    darkMode = v;
    await SettingsService.setDarkMode(v);
    notifyListeners();
  }

  Future<void> setThemePreset(String id) async {
    themePresetId = id == 'default' ? 'default' : AppTheme.presetById(id).id;
    await SettingsService.setThemePresetId(themePresetId);
    notifyListeners();
  }

  Future<void> setFont(String id) async {
    fontId = AppFonts.byId(id).id;
    await SettingsService.setFontId(fontId);
    notifyListeners();
  }

  /// Saves the UI style WITHOUT notifying: the new style applies
  /// only when the app restarts (picker shows the restart popup),
  /// so nothing changes under the user's finger mid-flow.
  Future<void> setUiStyle(String id) async {
    uiStyleId = UiStyles.byId(id).id;
    await SettingsService.setUiStyleId(uiStyleId);
  }

  Future<void> setCurrency(String code) async {
    currency = currencyByCode(code);
    await SettingsService.setCurrencyCode(code);
    notifyListeners();
  }

  Future<void> setLanguage(String code) async {
    language = code;
    await SettingsService.setLanguageCode(code);
    notifyListeners();
  }

  Future<void> saveTxn(Txn t) async {
    // Month lock: no adding/editing in a locked month (also cannot
    // move an entry out of one). Only fires when a lock row exists,
    // so unlocked use and existing tests are unaffected.
    if (isDateLocked(t.date)) throw StateError('Month locked');
    if (t.id != null) {
      final old = [...txns, ...trashedTxns].where((x) => x.id == t.id);
      if (old.isNotEmpty && isDateLocked(old.first.date)) {
        throw StateError('Month locked');
      }
    }
    final before = monthExpense;
    if (t.id == null) {
      await _db.insertTxn(t);
    } else {
      await _db.updateTxn(t);
      await _recordHistory('Edited', t);
    }
    await refresh();
    if (t.type == TxnType.expense &&
        FeatureLogic.crossed80(before, monthExpense, overallBudgetLimit)) {
      await NotificationService.instance.showBudgetAlert(
          'Budget 80% used', 'Spent ${moneyRaw(monthExpense)} of ${moneyRaw(overallBudgetLimit)}');
    }
  }

  Future<void> setProfileName(String v) async {
    profileName = v.trim();
    await ProfileService.setName(profileName);
    notifyListeners();
  }

  /// Save cropped photo bytes (from the crop screen) as the
  /// profile photo.
  Future<void> setProfilePhoto(List<int> pngBytes) async {
    profilePhotoPath =
        await ProfileService.savePhoto(Uint8List.fromList(pngBytes));
    notifyListeners();
  }

  Future<void> removeProfilePhoto() async {
    profilePhotoPath = null;
    await ProfileService.removePhoto();
    notifyListeners();
  }

  Future<void> setHideBalances(bool v) async {
    hideBalances = v;
    await SettingsService.setHideBalances(v);
    notifyListeners();
  }
  Future<void> setBiometric(bool v) async {
    biometric = v;
    await SettingsService.setBiometric(v);
    notifyListeners();
  }
  Future<void> setSalaryDay(int v) async {
    salaryDay = v;
    await SettingsService.setSalaryDay(v);
    notifyListeners();
  }
  Future<void> setBudgetRollover(bool v) async {
    budgetRollover = v;
    await SettingsService.setBudgetRollover(v);
    notifyListeners();
  }
  Future<void> setActiveBook(String v) async {
    activeBook = v.isEmpty ? 'Personal' : v;
    await SettingsService.setActiveBook(activeBook);
    notifyListeners();
  }
  Future<void> setLakhFormat(bool v) async {
    lakhFormat = v;
    await SettingsService.setLakhFormat(v);
    notifyListeners();
  }
  Future<void> setLargeText(bool v) async {
    largeText = v;
    await SettingsService.setLargeText(v);
    notifyListeners();
  }
  Future<void> setAutoBackupDays(int v) async {
    autoBackupDays = v.clamp(0, 365);
    await SettingsService.setAutoBackupDays(autoBackupDays);
    notifyListeners();
  }

  /// Stamp a successful backup (drives the auto-backup reminder).
  Future<void> markBackupDone() async {
    lastBackupAt = DateTime.now().toIso8601String();
    await SettingsService.setLastBackupAt(lastBackupAt);
    notifyListeners();
  }

  /// True when a backup is due: auto-backup on and never backed up,
  /// or the last backup is at least [autoBackupDays] old.
  bool get backupDue {
    if (autoBackupDays <= 0) return false;
    final last = DateTime.tryParse(lastBackupAt);
    if (last == null) return true;
    return DateTime.now().difference(last).inDays >= autoBackupDays;
  }
  /// Returns false when the row was ignored as a duplicate
  /// (unique-key conflict), so callers can tell the user.
  Future<bool> addFeatureRow(String table, Map<String, Object?> row) async {
    final id = await _db.insertRow(table, row);
    await refresh();
    return id > 0;
  }
  Future<void> updateFeatureRow(String table, Map<String, Object?> row) async {
    await _db.updateRow(table, row);
    await refresh();
  }
  Future<void> deleteFeatureRow(String table, int id) async {
    await _db.deleteRow(table, id);
    await refresh();
  }
  List<String> get knownPayees => {
        for (final t in txns) if (t.payee.isNotEmpty) t.payee,
        for (final t in txns) if (t.note.isNotEmpty) t.note,
      }.toList()
        ..sort();
  List<String> get knownTags => {
        for (final t in txns)
          ...t.tags.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty),
      }.toList()
        ..sort();

  Future<void> deleteTxn(int id) async {
    await _db.deleteTxn(id);
    await refresh();
  }

  Future<void> importTxns(List<Txn> list) async {
    await _db.insertTxns(list);
    await refresh();
  }

  Future<void> addWallet(Wallet w) async {
    await _db.insertWallet(w);
    await refresh();
  }

  Future<void> updateWallet(Wallet w, String oldName) async {
    await _db.updateWallet(w, oldName);
    await refresh();
  }

  bool walletInUse(String name) =>
      txns.any((t) => t.wallet == name || t.toWallet == name);

  Future<void> deleteWallet(int id) async {
    await _db.deleteWallet(id);
    await refresh();
  }

  double walletBalance(Wallet w) => Calculations.walletBalance(w, txns);

  Future<void> saveBudget(Budget b) async {
    await _db.upsertBudget(b);
    await refresh();
  }

  Future<void> deleteBudget(int id) async {
    await _db.deleteBudget(id);
    await refresh();
  }

  double spentForBudget(Budget b) {
    final month = Calculations.inMonth(txns, b.year, b.month);
    if (b.category == 'Overall') return Calculations.totalExpense(month);
    return Calculations.expenseByCategory(month)[b.category] ?? 0;
  }

  Future<void> saveGoal(SavingsGoal g) async {
    if (g.id == null) {
      await _db.insertGoal(g);
    } else {
      await _db.updateGoal(g);
    }
    await refresh();
  }

  Future<void> deleteGoal(int id) async {
    await _db.deleteGoal(id);
    await refresh();
  }

  Future<void> saveReminder(BillReminder r) async {
    int? id = r.id;
    if (r.id == null) {
      id = await _db.insertReminder(r);
    } else {
      await _db.updateReminder(r);
    }
    await refresh();
    final saved = reminders.where((x) => x.id == id);
    if (saved.isNotEmpty) {
      await NotificationService.instance
          .scheduleReminder(saved.first, money(saved.first.amount));
    }
  }

  /// Marking a bill paid records the expense; recurring bills roll
  /// forward to the next due date instead of staying paid forever.
  Future<void> setReminderPaid(BillReminder r, bool paid) async {
    if (!paid) {
      await saveReminder(r.copyWith(isPaid: false));
      return;
    }
    await _db.insertTxn(Txn(
      amount: r.amount,
      category: 'Bills',
      type: TxnType.expense,
      date: now,
      note: r.title,
      paymentMode: 'Cash',
      wallet: wallets.isEmpty ? 'Cash' : wallets.first.name,
      book: activeBook,
    ));
    if (r.recurrence == 'monthly' || r.recurrence == 'yearly') {
      var next = r.recurrence == 'monthly'
          ? DateTime(r.dueDate.year, r.dueDate.month + 1, r.dueDate.day)
          : DateTime(r.dueDate.year + 1, r.dueDate.month, r.dueDate.day);
      while (!next.isAfter(now)) {
        next = r.recurrence == 'monthly'
            ? DateTime(next.year, next.month + 1, next.day)
            : DateTime(next.year + 1, next.month, next.day);
      }
      await saveReminder(r.copyWith(isPaid: false, dueDate: next));
    } else {
      await saveReminder(r.copyWith(isPaid: true));
    }
  }

  Future<void> deleteReminder(BillReminder r) async {
    await NotificationService.instance.cancelReminder(r);
    if (r.id != null) await _db.deleteReminder(r.id!);
    await refresh();
  }

  // ---- attach-bill: merchant learning + duplicates ----
  List<MerchantRule> get merchantRules => [
        for (final r in features['merchant_rules'] ?? [])
          MerchantRule.fromMap(r)
      ];

  /// Category for a parsed bill: learned rule (VPA > GSTIN > name) wins,
  /// then built-in seed, else null. [learned] says which source fired.
  ({String? category, bool learned}) categoryForBill(ParsedBill bill) {
    final rule = BillParser.matchRule(bill, merchantRules);
    if (rule != null) return (category: rule.category, learned: true);
    return (category: BillParser.seedCategory(bill), learned: false);
  }

  /// Apply this merchant's learned amount label (e.g. "net payable"):
  /// the amount next to that label becomes the pre-selected amount.
  ParsedBill learnedBill(ParsedBill bill) {
    final rule = BillParser.matchRule(bill, merchantRules);
    if (rule == null || rule.preferredAmountLabel.isEmpty) return bill;
    return BillParser.applyPreferredAmountLabel(
        bill, rule.preferredAmountLabel);
  }

  DuplicateHit? duplicateForBill(ParsedBill bill, {int? excludeId}) =>
      BillParser.duplicate(
          bill,
          txns
              .where((t) => t.id != excludeId)
              .map((t) => (
                    amount: t.amount,
                    date: t.date,
                    merchant: t.payee.isNotEmpty ? t.payee : t.note,
                    utr: t.utr,
                    imageHash: t.imageHash,
                  )));

  /// Remember merchant -> category under every available key so the next
  /// bill from this shop / UPI id auto-categorises (Zoho/Dext model).
  /// [preferredAmountLabel] is the amount label the user picked/confirmed
  /// on the review screen; empty keeps any previously learned label.
  Future<void> learnMerchant({
    required String merchant,
    required String category,
    String vpa = '',
    String gstin = '',
    String paymentMode = '',
    String preferredAmountLabel = '',
  }) async {
    if (category.isEmpty) return;
    final keys = <(String, String)>[
      if (vpa.isNotEmpty) ('vpa', vpa.toLowerCase()),
      if (gstin.isNotEmpty) ('gstin', gstin.toUpperCase()),
      if (BillParser.normalizeMerchant(merchant).isNotEmpty)
        ('name', BillParser.normalizeMerchant(merchant)),
    ];
    for (final k in keys) {
      final existing = merchantRules
          .where((r) => r.keyType == k.$1 && r.key == k.$2)
          .toList();
      final row = MerchantRule(
        id: existing.isEmpty ? null : existing.first.id,
        keyType: k.$1,
        key: k.$2,
        displayName: merchant,
        category: category,
        paymentMode: paymentMode,
        preferredAmountLabel: preferredAmountLabel.isNotEmpty
            ? BillParser.normalizeAmountLabel(preferredAmountLabel)
            : (existing.isEmpty
                ? ''
                : existing.first.preferredAmountLabel),
        hitCount: existing.isEmpty ? 1 : existing.first.hitCount + 1,
      ).toMap();
      if (existing.isEmpty) {
        await _db.insertRow('merchant_rules', row);
      } else {
        await _db.updateRow('merchant_rules', row);
      }
    }
    if (keys.isNotEmpty) await refresh();
  }

  Future<void> addCustomCategory(String name) async {
    await _db.addCustomCategory(name);
    await refresh();
  }

  Future<void> deleteCustomCategory(String name) async {
    await _db.deleteCustomCategory(name);
    await refresh();
  }

  Future<void> renameCustomCategory(String oldName, String newName) async {
    await _db.renameCustomCategory(oldName, newName);
    await refresh();
  }

  // ---- voice entry: learned keyword -> category + save/undo ----
  Map<String, String> get voiceLearned => {
        for (final r in features['voice_rules'] ?? [])
          if ((r['keyword'] ?? '').toString().isNotEmpty)
            r['keyword'].toString(): (r['category'] ?? 'Other').toString(),
      };

  Future<void> learnVoiceKeyword(String keyword, String category) async {
    final key = VoiceParser.normalize(keyword);
    if (key.isEmpty || category.isEmpty) return;
    final existing = (features['voice_rules'] ?? [])
        .where((r) => r['keyword'] == key)
        .toList();
    final row = <String, Object?>{
      'keyword': key,
      'category': category,
      'hitCount':
          existing.isEmpty ? 1 : ((existing.first['hitCount'] as num?) ?? 0) + 1,
    };
    if (existing.isEmpty) {
      await _db.insertRow('voice_rules', row);
    } else {
      await _db.updateRow('voice_rules', {...row, 'id': existing.first['id']});
    }
    await refresh();
  }

  /// Save previewed voice drafts. Returns ids for Undo:
  /// (txnIds, udhaarIds). Never called without user preview confirm.
  Future<({List<int> txnIds, List<int> udhaarIds})> saveVoiceEntries(
      List<VoiceDraft> drafts) async {
    final txnIds = <int>[];
    final udhaarIds = <int>[];
    final fallbackWallet = wallets.isEmpty ? 'Cash' : wallets.first.name;
    for (final d in drafts) {
      final amount = d.amount ?? 0;
      if (amount <= 0) continue;
      switch (d.type) {
        case VoiceEntryType.udhaarDiya:
        case VoiceEntryType.udhaarLiya:
        case VoiceEntryType.udhaarWapas:
          final person = d.person.trim().isEmpty ? 'Unknown' : d.person.trim();
          await _db.insertRow('people', {'name': person});
          // wapas: repaid amount on a lent entry reduces balance owed
          final id = await _db.insertRow('udhaar', {
            'person': person,
            'lent': d.type == VoiceEntryType.udhaarLiya ? 0 : 1,
            'amount': d.type == VoiceEntryType.udhaarWapas ? 0 : amount,
            'repaid': d.type == VoiceEntryType.udhaarWapas ? amount : 0,
            'date': d.date.toIso8601String(),
            'note': d.note.isEmpty ? 'Voice entry' : d.note,
          });
          if (id > 0) udhaarIds.add(id);
        case VoiceEntryType.expense:
        case VoiceEntryType.income:
        case VoiceEntryType.transfer:
          final wallet = d.wallet.isEmpty ? fallbackWallet : d.wallet;
          final id = await _db.insertTxn(Txn(
            amount: amount,
            category: d.category,
            type: switch (d.type) {
              VoiceEntryType.income => TxnType.income,
              VoiceEntryType.transfer => TxnType.transfer,
              _ => TxnType.expense,
            },
            date: d.date,
            note: d.note,
            paymentMode: paymentModeForWallet(wallet),
            wallet: wallet,
            toWallet: d.type == VoiceEntryType.transfer
                ? (d.toWallet.isEmpty ? fallbackWallet : d.toWallet)
                : '',
            payee: d.person,
            source: 'voice',
            book: activeBook,
          ));
          txnIds.add(id);
      }
      // Learn from a category correction made in preview.
      if (d.keyword.isNotEmpty &&
          d.parsedCategory.isNotEmpty &&
          d.category != d.parsedCategory &&
          (d.type == VoiceEntryType.expense ||
              d.type == VoiceEntryType.income)) {
        await learnVoiceKeyword(d.keyword, d.category);
      }
    }
    await refresh();
    return (txnIds: txnIds, udhaarIds: udhaarIds);
  }

  Future<void> undoVoiceEntries(
      ({List<int> txnIds, List<int> udhaarIds}) saved) async {
    for (final id in saved.txnIds) {
      await _db.deleteTxn(id);
    }
    for (final id in saved.udhaarIds) {
      await _db.deleteRow('udhaar', id);
    }
    await refresh();
  }

  // ---- v2.13 mega: trash / cleared / month lock / history ----
  Txn? _txnById(int id) {
    for (final t in [...txns, ...trashedTxns]) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Best-effort edit history in mega_records (kind 'history').
  /// Never blocks or fails the actual save/trash.
  Future<void> _recordHistory(String action, Txn t) async {
    try {
      await _db.insertRow('mega_records', {
        'kind': 'history',
        'title': '$action ${t.category} ${t.amount.toStringAsFixed(2)}',
        'amount': t.amount,
        'date': DateTime.now().toIso8601String(),
        'json': jsonEncode({
          'action': action,
          'txnId': t.id,
          'category': t.category,
          'amount': t.amount,
          'type': t.type.name,
          'date': t.date.toIso8601String(),
          'note': t.note,
          'payee': t.payee,
          'wallet': t.wallet,
          'book': t.book,
        }),
      });
    } catch (e) {
      debugPrint('history record failed: $e');
    }
  }

  /// Move to trash (soft delete). Totals exclude trashed entries;
  /// restore with [restoreTxn] or remove with [permanentDeleteTxn].
  Future<void> trashTxn(Txn t) async {
    if (t.id == null) return;
    await _db.updateTxnFields(
        t.id!, {'deletedAt': DateTime.now().toIso8601String()});
    await _recordHistory('Trashed', t);
    await refresh();
  }

  Future<void> trashTxnById(int id) async {
    final t = _txnById(id);
    if (t != null) await trashTxn(t);
  }

  Future<void> restoreTxn(Txn t) async {
    if (t.id == null) return;
    await _db.updateTxnFields(t.id!, {'deletedAt': ''});
    await refresh();
  }

  Future<void> restoreTxnById(int id) async {
    await _db.updateTxnFields(id, {'deletedAt': ''});
    await refresh();
  }

  Future<void> permanentDeleteTxn(int id) async {
    await _db.deleteTxn(id);
    await refresh();
  }

  /// Toggle reconciled/cleared flag (bank-statement matching).
  Future<void> toggleCleared(Txn t) async {
    if (t.id == null) return;
    await _db.updateTxnFields(t.id!, {'cleared': t.cleared ? 0 : 1});
    await refresh();
  }

  static String monthKeyFor(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';

  bool isMonthLocked(String monthKey) => (features['month_locks'] ?? [])
      .any((r) =>
          r['monthKey'] == monthKey &&
          (r['locked'] == 1 || r['locked'] == true));

  bool isDateLocked(DateTime d) => isMonthLocked(monthKeyFor(d));

  Future<void> setMonthLock(String monthKey, bool locked) async {
    final rows = (features['month_locks'] ?? [])
        .where((r) => r['monthKey'] == monthKey)
        .toList();
    if (rows.isEmpty) {
      await _db.insertRow(
          'month_locks', {'monthKey': monthKey, 'locked': locked ? 1 : 0});
    } else {
      await _db.updateRow('month_locks',
          {'id': rows.first['id'], 'monthKey': monthKey, 'locked': locked ? 1 : 0});
    }
    await refresh();
  }

  // ---- v2.13 mega: bank-statement import ----
  static String _guessCategory(String text, bool isDebit) {
    final s = text.toLowerCase();
    bool has(List<String> keys) => keys.any(s.contains);
    if (!isDebit) {
      if (has(['salary', 'payroll'])) return 'Salary';
      if (has(['interest', 'dividend'])) return 'Other Income';
      if (has(['freelance', 'consulting'])) return 'Freelance';
      if (has(['refund', 'reversal', 'cashback'])) return 'Other Income';
      return 'Other Income';
    }
    if (has(['swiggy', 'zomato', 'restaurant', 'cafe', 'food', 'dhaba'])) {
      return 'Food';
    }
    if (has(['bigbasket', 'blinkit', 'zepto', 'grocery', 'kirana', 'dmart'])) {
      return 'Food';
    }
    if (has(['uber', 'ola', 'rapido', 'petrol', 'fuel', 'irctc', 'railway',
        'metro', 'bus', 'fastag', 'toll'])) {
      return 'Travel';
    }
    if (has(['amazon', 'flipkart', 'myntra', 'meesho', 'ajio', 'shopping'])) {
      return 'Shopping';
    }
    if (has(['electricity', 'bill', 'recharge', 'jio', 'airtel', 'vi ',
        'broadband', 'dth', 'gas'])) {
      return 'Bills';
    }
    if (has(['rent'])) return 'Rent';
    if (has(['pharmacy', 'medical', 'hospital', 'clinic', 'apollo'])) {
      return 'Health';
    }
    if (has(['school', 'college', 'course', 'udemy', 'fees'])) {
      return 'Education';
    }
    if (has(['netflix', 'hotstar', 'prime video', 'spotify', 'movie',
        'bookmyshow'])) {
      return 'Entertainment';
    }
    if (has(['atm', 'cash withdrawal', 'cash wdl'])) return 'Other';
    return 'Other';
  }

  /// Import parsed bank-statement rows into [wallet] / active book.
  /// Skips duplicates (MegaLogic.isDuplicateTxn against live + trashed
  /// + rows imported earlier in this batch), non-positive amounts and
  /// rows in locked months. Records an import_batches row so the
  /// import can be undone. Returns the new transaction ids.
  Future<List<int>> importStatementRows(
      List<StatementRow> rows, String wallet) async {
    final ids = <int>[];
    final working = [...txns, ...trashedTxns];
    for (final row in rows) {
      if (row.amount <= 0) continue;
      if (isDateLocked(row.date)) continue;
      final merchant = MegaLogic.cleanMerchant(row.description);
      final guessed = MegaLogic.merchantCategory(
              merchant.isEmpty ? row.description : merchant, const {}) ??
          _guessCategory(
              merchant.isEmpty ? row.description : merchant, row.isDebit);
      final txn = Txn(
        amount: row.amount,
        // Normalise to this app's canonical category names.
        category: switch (guessed) {
          'Groceries' => 'Food',
          'Transport' => 'Travel',
          _ => guessed,
        },
        type: row.isDebit ? TxnType.expense : TxnType.income,
        date: row.date,
        note: row.description,
        paymentMode: paymentModeForWallet(wallet),
        wallet: wallet,
        payee: merchant,
        utr: row.ref,
        source: 'statement',
        book: activeBook,
        cleared: true,
      );
      if (MegaLogic.isDuplicateTxn(txn, working)) continue;
      final id = await _db.insertTxn(txn);
      ids.add(id);
      working.add(txn.copyWith(id: id));
    }
    if (ids.isNotEmpty) {
      await _db.insertRow('import_batches', {
        'name': 'Statement $wallet',
        'count': ids.length,
        'createdAt': DateTime.now().toIso8601String(),
        // CSV ids (mega_screens past-imports undo parses CSV;
        // undoImportBatch below accepts CSV or JSON).
        'txnIds': ids.join(','),
      });
    }
    await refresh();
    return ids;
  }

  /// Undo a statement import: permanently deletes those transactions
  /// and any import_batches row that references them.
  Future<void> undoImportBatch(List<int> ids) async {
    final idSet = ids.toSet();
    for (final id in ids) {
      await _db.deleteTxn(id);
    }
    for (final batch in features['import_batches'] ?? []) {
      final raw = (batch['txnIds'] ?? '').toString();
      List<int> batchIds;
      try {
        batchIds = (jsonDecode(raw) as List)
            .map((e) => (e as num).toInt())
            .toList();
      } catch (_) {
        batchIds = raw
            .split(',')
            .map((e) => int.tryParse(e.trim()))
            .whereType<int>()
            .toList();
      }
      if (batchIds.any(idSet.contains) && batch['id'] is int) {
        await _db.deleteRow('import_batches', batch['id'] as int);
      }
    }
    await refresh();
  }
}
