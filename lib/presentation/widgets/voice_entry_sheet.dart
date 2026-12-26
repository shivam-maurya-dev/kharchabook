import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../core/voice_parser.dart';
import '../../data/settings_service.dart';
import '../../domain/category.dart';
import '../state/app_state.dart';

/// Voice entry: mic -> listening sheet (live transcript, language chips,
/// offline-preferred) -> preview cards (Edit / Delete / type change) ->
/// Save All. Nothing is ever auto-saved. Typed quick-add uses the same
/// parser as fallback.
Future<void> showVoiceEntrySheet(BuildContext context, AppState state) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => VoiceEntrySheet(state: state),
    );

const _locales = <(String, String)>[
  ('en-IN', 'Hinglish'),
  ('hi-IN', 'हिन्दी'),
  ('gu-IN', 'ગુજરાતી'),
  ('en-US', 'English'),
];

const _typeLabels = <VoiceEntryType, String>{
  VoiceEntryType.expense: 'Expense',
  VoiceEntryType.income: 'Income',
  VoiceEntryType.transfer: 'Transfer',
  VoiceEntryType.udhaarDiya: 'Udhaar diya',
  VoiceEntryType.udhaarLiya: 'Udhaar liya',
  VoiceEntryType.udhaarWapas: 'Udhaar wapas',
};

class VoiceEntrySheet extends StatefulWidget {
  final AppState state;
  const VoiceEntrySheet({super.key, required this.state});
  @override
  State<VoiceEntrySheet> createState() => _VoiceEntrySheetState();
}

class _VoiceEntrySheetState extends State<VoiceEntrySheet> {
  final _speech = SpeechToText();
  final _text = TextEditingController();
  bool _ready = false;
  bool _listening = false;
  bool _offlineOnly = true;
  String _locale = 'en-IN';
  String _transcript = '';
  String? _error;
  double _level = 0;
  List<VoiceDraft>? _drafts;
  final _amountCtrls = <int, TextEditingController>{};

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final locale = await SettingsService.voiceLocale();
    final offline = await SettingsService.voiceOfflineOnly();
    if (!mounted) return;
    setState(() {
      _locale = locale;
      _offlineOnly = offline;
    });
  }

  @override
  void dispose() {
    _speech.cancel();
    _text.dispose();
    for (final c in _amountCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<bool> _disclosure() async {
    if (await SettingsService.voiceDisclosureSeen()) return true;
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.mic),
        title: const Text('Voice entry'),
        content: const Text(
            'Bol ke entry karne ke liye mic use hoga. Offline mode me '
            'awaaz phone se bahar nahi jaati. Agar phone me us language '
            'ka offline pack nahi hai to online recognition lag sakta '
            'hai — aap Offline only band karke allow kar sakte hain. '
            'Koi audio save nahi hota, entry hamesha preview ke baad '
            'hi save hogi.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Continue')),
        ],
      ),
    );
    if (ok == true) await SettingsService.setVoiceDisclosureSeen();
    return ok == true;
  }

  Future<void> _toggleListen() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    if (!await _disclosure()) return;
    setState(() => _error = null);
    if (!_ready) {
      _ready = await _speech.initialize(
        onError: _onError,
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'done' || status == 'notListening') {
            setState(() {
              _listening = false;
              _level = 0;
            });
          }
        },
      );
      if (!_ready) {
        if (mounted) {
          setState(() => _error =
              'Mic permission ya voice recognition available nahi hai. '
              'Neeche type karke bhi entry kar sakte hain.');
        }
        return;
      }
    }
    setState(() {
      _transcript = '';
      _drafts = null;
    });
    await _speech.listen(
      onResult: _onResult,
      listenFor: const Duration(seconds: 25),
      pauseFor: const Duration(seconds: 4),
      localeId: _locale,
      onSoundLevelChange: (level) {
        if (mounted) setState(() => _level = level);
      },
      listenOptions: SpeechListenOptions(
        onDevice: _offlineOnly,
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.confirmation,
      ),
    );
    if (mounted) setState(() => _listening = true);
  }

  void _onResult(SpeechRecognitionResult result) {
    if (!mounted) return;
    setState(() {
      _transcript = result.recognizedWords;
      _text.text = _transcript;
      if (result.finalResult) _listening = false;
    });
  }

  void _onError(SpeechRecognitionError error) {
    if (!mounted) return;
    final msg = switch (error.errorMsg) {
      'error_no_match' || 'error_speech_timeout' =>
        'Sunai nahi diya, phir try karein ya type karein.',
      'error_language_unavailable' || 'error_language_not_supported' =>
        'Is language ka offline voice pack phone me nahi hai. '
            'Offline only band karke try karein, ya system Settings me '
            'offline speech pack download karein.',
      'error_network' || 'error_network_timeout' =>
        'Network problem hai. Offline only on karke ya type karke try karein.',
      'error_permission' || 'error_insufficient_permissions' =>
        'Mic permission nahi mili. Settings me permission dekar ya '
            'type karke entry karein.',
      _ => 'Voice recognition me problem aayi (${error.errorMsg}). '
          'Type karke entry kar sakte hain.',
    };
    setState(() {
      _error = msg;
      _listening = false;
      _level = 0;
    });
  }

  void _preview() {
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Pehle bolo ya type karo, jaise "chai 40".');
      return;
    }
    final drafts = VoiceParser.parse(
      text,
      wallets: [for (final w in state.wallets) w.name],
      learned: state.voiceLearned,
    );
    for (final c in _amountCtrls.values) {
      c.dispose();
    }
    _amountCtrls.clear();
    setState(() {
      _drafts = drafts;
      _error = null;
    });
  }

  Future<void> _saveAll() async {
    final drafts = _drafts ?? [];
    // pull edited amounts from controllers
    for (var i = 0; i < drafts.length; i++) {
      final ctrl = _amountCtrls[i];
      if (ctrl != null) {
        drafts[i].amount = double.tryParse(ctrl.text.trim());
      }
    }
    final invalid = drafts.where((d) => (d.amount ?? 0) <= 0).toList();
    if (drafts.isEmpty || invalid.isNotEmpty) {
      setState(() => _error = 'Har entry ka amount sahi bharo.');
      return;
    }
    final saved = await state.saveVoiceEntries(drafts);
    final count = saved.txnIds.length + saved.udhaarIds.length;
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('$count ${count == 1 ? 'entry' : 'entries'} added'),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => state.undoVoiceEntries(saved),
      ),
    ));
  }

  List<String> get _walletNames => [
        for (final w in state.wallets) w.name,
        if (state.wallets.isEmpty) 'Cash',
      ];

  List<String> _categoriesFor(VoiceEntryType type) {
    final base = type == VoiceEntryType.income
        ? [for (final c in incomeCategories) c.name]
        : [for (final c in expenseCategories) c.name];
    return {...base, ...state.customCategories}.toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final drafts = _drafts;
    return Padding(
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.92),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Icon(Icons.mic, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text('Voice entry', style: theme.textTheme.titleLarge),
                const Spacer(),
                IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close)),
              ]),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final (id, label) in _locales)
                    ChoiceChip(
                      label: Text(label),
                      selected: _locale == id,
                      onSelected: _listening
                          ? null
                          : (_) {
                              setState(() => _locale = id);
                              SettingsService.setVoiceLocale(id);
                            },
                    ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Offline only'),
                subtitle: const Text(
                    'Awaaz phone se bahar nahi jayegi (pack ho to)'),
                value: _offlineOnly,
                onChanged: _listening
                    ? null
                    : (v) {
                        setState(() => _offlineOnly = v);
                        SettingsService.setVoiceOfflineOnly(v);
                      },
              ),
              const SizedBox(height: 4),
              // sound level bars
              SizedBox(
                height: 36,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 9; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        width: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        height: _listening
                            ? (6 + ((_level + 2) * (i.isEven ? 2.2 : 1.4)))
                                .clamp(6, 34)
                                .toDouble()
                            : 6,
                        decoration: BoxDecoration(
                          color: _listening
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: _toggleListen,
                icon: Icon(_listening ? Icons.stop : Icons.mic),
                label: Text(_listening ? 'Stop' : 'Bolo (Tap to speak)'),
              ),
              const SizedBox(height: 8),
              Text(
                _listening
                    ? (_transcript.isEmpty
                        ? 'Sun raha hoon… jaise "chai 40 aur auto 120"'
                        : _transcript)
                    : 'Example: "kal petrol 500 UPI se" • '
                        '"salary mili 10000" • "Rahul ko 500 udhaar diye"',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _text,
                minLines: 1,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Bolna / type karna (quick add)',
                  hintText: 'chai 40 aur auto 120',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() => _drafts = null),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!,
                    style: TextStyle(color: theme.colorScheme.error)),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _listening ? null : _preview,
                icon: const Icon(Icons.preview),
                label: const Text('Preview dekho'),
              ),
              if (drafts != null) ...[
                const SizedBox(height: 16),
                Text('Preview — check karke Save karo',
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                for (var i = 0; i < drafts.length; i++)
                  _draftCard(context, drafts[i], i),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: drafts.isEmpty ? null : _saveAll,
                  icon: const Icon(Icons.save),
                  label: Text('Save All (${drafts.length})'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _draftCard(BuildContext context, VoiceDraft d, int i) {
    final theme = Theme.of(context);
    final amountCtrl = _amountCtrls.putIfAbsent(
        i,
        () => TextEditingController(
            text: d.amount == null
                ? ''
                : (d.amount! % 1 == 0
                    ? d.amount!.toInt().toString()
                    : d.amount.toString())));
    final isUdhaar = d.type == VoiceEntryType.udhaarDiya ||
        d.type == VoiceEntryType.udhaarLiya ||
        d.type == VoiceEntryType.udhaarWapas;
    final categories = _categoriesFor(d.type);
    if (!categories.contains(d.category)) categories.add(d.category);
    final wallets = _walletNames;
    if (d.wallet.isNotEmpty && !wallets.contains(d.wallet)) {
      wallets.add(d.wallet);
    }
    if (d.toWallet.isNotEmpty && !wallets.contains(d.toWallet)) {
      wallets.add(d.toWallet);
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<VoiceEntryType>(
                  value: d.type,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: [
                    for (final e in _typeLabels.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setState(() {
                    d.type = v ?? d.type;
                    final cats = _categoriesFor(d.type);
                    if (!cats.contains(d.category)) {
                      d.category = cats.first;
                    }
                  }),
                ),
              ),
              IconButton(
                tooltip: 'Delete',
                icon: Icon(Icons.delete_outline,
                    color: theme.colorScheme.error),
                onPressed: () => setState(() {
                  _drafts!.removeAt(i);
                  _amountCtrls.remove(i)?.dispose();
                }),
              ),
            ]),
            const SizedBox(height: 10),
            TextField(
              controller: amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Amount ₹',
                border: const OutlineInputBorder(),
                helperText: d.amount == null
                    ? 'Amount samajh nahi aaya — yahan bharo'
                    : (d.amountFromWords ? 'Shabdon se samjha' : null),
              ),
            ),
            if (!isUdhaar) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: d.category,
                decoration: InputDecoration(
                    labelText: 'Category',
                    helperText:
                        d.categoryGuessed ? 'Category guess hai, check karo' : null),
                items: [
                  for (final c in categories)
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) => setState(() => d.category = v ?? d.category),
              ),
            ],
            if (isUdhaar) ...[
              const SizedBox(height: 10),
              TextFormField(
                initialValue: d.person,
                decoration: const InputDecoration(
                    labelText: 'Person name', border: OutlineInputBorder()),
                onChanged: (v) => d.person = v,
              ),
            ],
            if (!isUdhaar) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value:
                        wallets.contains(d.wallet) ? d.wallet : wallets.first,
                    decoration: InputDecoration(
                        labelText: d.type == VoiceEntryType.transfer
                            ? 'From wallet'
                            : (d.type == VoiceEntryType.income
                                ? 'Received in'
                                : 'Paid from')),
                    items: [
                      for (final w in wallets)
                        DropdownMenuItem(value: w, child: Text(w)),
                    ],
                    onChanged: (v) => setState(() => d.wallet = v ?? d.wallet),
                  ),
                ),
                if (d.type == VoiceEntryType.transfer) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: wallets.contains(d.toWallet)
                          ? d.toWallet
                          : wallets.last,
                      decoration:
                          const InputDecoration(labelText: 'To wallet'),
                      items: [
                        for (final w in wallets)
                          DropdownMenuItem(value: w, child: Text(w)),
                      ],
                      onChanged: (v) =>
                          setState(() => d.toWallet = v ?? d.toWallet),
                    ),
                  ),
                ],
              ]),
            ],
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today),
                  label: Text(DateFormat('dd MMM yyyy').format(d.date)),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: d.date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now()
                          .add(const Duration(days: 365)),
                    );
                    if (picked != null && mounted) {
                      setState(() => d.date = picked);
                    }
                  },
                ),
              ),
            ]),
            const SizedBox(height: 10),
            TextFormField(
              initialValue: d.note,
              decoration: const InputDecoration(
                  labelText: 'Note', border: OutlineInputBorder()),
              onChanged: (v) => d.note = v,
            ),
          ],
        ),
      ),
    );
  }
}
