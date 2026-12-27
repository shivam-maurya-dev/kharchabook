import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../core/voice_parser.dart';
import '../../data/settings_service.dart';
import '../../domain/category.dart';
import '../state/app_state.dart';
import 'app_toast.dart';

/// Voice entry: mic -> listening sheet (live transcript, language chips)
/// -> preview cards (Edit / Delete / type change) -> Save All. Nothing
/// is ever auto-saved. Typed quick-add uses the same parser as fallback.
///
/// Recognition defaults to ONLINE (system recognizer): most phones have
/// no offline pack for en-IN/hi-IN/gu-IN, and forcing on-device made
/// the recognizer report a network error even with internet ON
/// (v2.11.0 bug). The user can prefer offline; if on-device then
/// fails, we auto-retry online once instead of showing a wrong
/// "no internet" message.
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
  bool _offlineOnly = false;
  String _locale = 'en-IN';
  String _transcript = '';
  String? _error;
  String? _notice;
  bool _usedOnDevice = false;
  bool _retriedOnline = false;
  double _level = 0;
  bool _saving = false;
  int? _savedCount; // non-null while the success tick/confetti shows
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
    unawaited(_speech.cancel().catchError((_) => false));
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
        scrollable: true,
        icon: const Icon(Icons.mic),
        title: const Text('Voice entry'),
        content: const Text(
            'Bol ke entry karne ke liye mic use hoga. Awaaz phone ke '
            'voice recognition service se text banti hai — internet '
            'on ho to online recognition chalta hai. "Offline pehle '
            'try karo" on karne par pehle phone ke andar try hoga, '
            'offline pack na ho to online automatically try hoga. '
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
    setState(() {
      _error = null;
      _notice = null;
    });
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
      _retriedOnline = false;
    });
    await _startListening(onDevice: _offlineOnly);
  }

  Future<void> _startListening({required bool onDevice}) async {
    _usedOnDevice = onDevice;
    await _speech.listen(
      onResult: _onResult,
      listenFor: const Duration(seconds: 25),
      pauseFor: const Duration(seconds: 4),
      localeId: _locale,
      onSoundLevelChange: (level) {
        // Live level drives the wave bars / blob / mic scale; skip
        // near-identical values so we don't rebuild for nothing.
        if (mounted && (level - _level).abs() > 0.05) {
          setState(() => _level = level);
        }
      },
      listenOptions: SpeechListenOptions(
        onDevice: onDevice,
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.confirmation,
      ),
    );
    if (mounted) setState(() => _listening = true);
  }

  /// On-device recognition failed (usually: no offline pack for the
  /// language — the recognizer often reports this as a network error
  /// even with internet ON). Retry once online instead of showing a
  /// wrong "no internet" message.
  Future<void> _retryOnline() async {
    _retriedOnline = true;
    if (!mounted) return;
    setState(() {
      _notice = 'Offline voice pack nahi mila — online try kar raha '
          'hoon, phir se bolo…';
      _error = null;
      _listening = false;
      _level = 0;
    });
    await _speech.cancel();
    // Give the recognizer a moment to release, else the new session
    // can fail with error_recognizer_busy.
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    await _startListening(onDevice: false);
  }

  void _onResult(SpeechRecognitionResult result) {
    if (!mounted) return;
    setState(() {
      _transcript = result.recognizedWords;
      _text.text = _transcript;
      _error = null;
      if (result.finalResult) {
        _listening = false;
        _notice = null;
      }
    });
  }

  void _onError(SpeechRecognitionError error) {
    if (!mounted) return;
    // Auto-fallback: on-device attempt failed before hearing anything
    // -> retry online once. (No-match/timeout/permission are not
    // pack problems, so they don't retry.)
    const fallbackErrors = {
      'error_language_unavailable',
      'error_language_not_supported',
      'error_network',
      'error_network_timeout',
      'error_server',
      'error_server_disconnected',
      'error_client',
    };
    if (_usedOnDevice &&
        !_retriedOnline &&
        _transcript.isEmpty &&
        fallbackErrors.contains(error.errorMsg)) {
      _retryOnline();
      return;
    }
    final msg = switch (error.errorMsg) {
      'error_no_match' || 'error_speech_timeout' =>
        'Sunai nahi diya, phir try karein ya type karein.',
      'error_language_unavailable' || 'error_language_not_supported' =>
        'Is language me voice recognition available nahi hai. '
            'Dusri language chunein ya type karke entry karein.',
      // Only reached on the online attempt, so this really is a
      // network problem — never shown for a missing offline pack.
      'error_network' || 'error_network_timeout' =>
        'Internet connection problem lag rahi hai. Internet check '
            'karke phir try karein, ya type karke entry karein.',
      'error_server' ||
      'error_server_disconnected' ||
      'error_too_many_requests' =>
        'Voice service abhi jawab nahi de rahi. Thodi der me phir '
            'try karein ya type karke entry karein.',
      'error_permission' || 'error_insufficient_permissions' =>
        'Mic permission nahi mili. Settings me permission dekar ya '
            'type karke entry karein.',
      'error_recognizer_busy' =>
        'Voice recognition busy hai, ek pal ruk kar phir try karein.',
      _ => 'Voice recognition me problem aayi (${error.errorMsg}). '
          'Type karke entry kar sakte hain.',
    };
    setState(() {
      _error = msg;
      _notice = null;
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
    if (_saving) return;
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
    // Capture before any await: the sheet pops below, but the
    // messenger/navigator live above it and stay valid.
    final navigator = Navigator.of(context);
    final toastContext = context;
    final animate = !MediaQuery.disableAnimationsOf(context);
    setState(() => _saving = true);
    final saved = await state.saveVoiceEntries(drafts);
    final count = saved.txnIds.length + saved.udhaarIds.length;
    if (!mounted) return;
    if (animate) {
      // Success tick + confetti, briefly, before the sheet closes.
      setState(() => _savedCount = count);
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
    }
    navigator.pop();
    AppToast.success(
      toastContext,
      '$count ${count == 1 ? 'entry' : 'entries'} added',
      actionLabel: 'Undo',
      onAction: () => state.undoVoiceEntries(saved),
    );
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
    if (_savedCount != null) {
      return Padding(
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SafeArea(
            top: false, child: VoiceSuccessView(count: _savedCount!)),
      );
    }
    return Padding(
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.92),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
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
                title: const Text('Offline pehle try karo'),
                subtitle: const Text(
                    'Phone me offline pack ho to awaaz bahar nahi '
                    'jayegi; pack na ho to online automatically '
                    'try hoga'),
                value: _offlineOnly,
                onChanged: _listening
                    ? null
                    : (v) {
                        setState(() => _offlineOnly = v);
                        SettingsService.setVoiceOfflineOnly(v);
                      },
              ),
              const SizedBox(height: 4),
              // Liquid blob + pulsing rings behind the mic, then the
              // live sound-wave bars driven by onSoundLevelChange.
              Center(
                child: VoiceListeningOrb(
                    listening: _listening, level: _level),
              ),
              VoiceWaveBars(listening: _listening, level: _level),
              const SizedBox(height: 4),
              FilledButton.icon(
                onPressed: _toggleListen,
                icon: Icon(_listening ? Icons.stop : Icons.mic),
                label: Text(_listening ? 'Stop' : 'Bolo (Tap to speak)'),
              ),
              const SizedBox(height: 8),
              if (_transcript.isNotEmpty)
                // Partial transcript: each new word pops in.
                LiveWordsPop(
                    text: _transcript, style: theme.textTheme.bodyLarge)
              else
                Text(
                  _listening
                      ? 'Sun raha hoon… jaise "chai 40 aur auto 120"'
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
              if (_notice != null) ...[
                const SizedBox(height: 10),
                Text(_notice!,
                    style: TextStyle(color: theme.colorScheme.primary)),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!,
                    style: TextStyle(color: theme.colorScheme.error)),
              ],
              if (drafts != null) ...[
                const SizedBox(height: 16),
                Text('Preview — check karke Save karo',
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                for (var i = 0; i < drafts.length; i++)
                  VoicePreviewFlyIn(
                    // Stable per draft so deleting one card does not
                    // replay the fly-in of the others.
                    key: ObjectKey(drafts[i]),
                    index: i,
                    child: _draftCard(context, drafts[i], i),
                  ),
              ],
            ],
                ),
              ),
            ),
            // Pinned action bar: Preview / Save All always fully
            // visible above the phone navigation bar (SafeArea),
            // never cut off at the bottom of the sheet.
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: drafts == null
                    ? SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _listening ? null : _preview,
                          icon: const Icon(Icons.preview),
                          label: const Text('Preview dekho'),
                        ),
                      )
                    : Row(children: [
                        OutlinedButton.icon(
                          onPressed: _listening ? null : _preview,
                          icon: const Icon(Icons.preview),
                          label: const Text('Preview'),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: drafts.isEmpty || _saving
                                ? null
                                : _saveAll,
                            icon: const Icon(Icons.save),
                            label: Text('Save All (${drafts.length})'),
                          ),
                        ),
                      ]),
              ),
            ),
          ],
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
            if (d.amount != null) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: VoiceAmountCountUp(
                  key: ValueKey(d.amount),
                  amount: d.amount!,
                  style: theme.textTheme.headlineSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700),
                ),
              ),
            ],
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

// ---------------------------------------------------------------------------
// Voice animations. All colours come from the theme colour scheme and
// every widget honours MediaQuery.disableAnimations (static frame, no
// confetti, final values shown immediately).
// ---------------------------------------------------------------------------

/// speech_to_text reports roughly -2 (quiet) .. 10 (loud).
double normalizeVoiceLevel(double level) =>
    ((level + 2) / 12).clamp(0.0, 1.0).toDouble();

/// 1. Sound-wave bars driven by the live sound level.
class VoiceWaveBars extends StatefulWidget {
  final bool listening;
  final double level;
  const VoiceWaveBars(
      {super.key, required this.listening, required this.level});

  @override
  State<VoiceWaveBars> createState() => _VoiceWaveBarsState();
}

class _VoiceWaveBarsState extends State<VoiceWaveBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _phase = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100));

  void _sync() {
    final animate =
        widget.listening && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_phase.isAnimating) {
      _phase.repeat();
    } else if (!animate && _phase.isAnimating) {
      _phase.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(VoiceWaveBars old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final disable = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: SizedBox(
        height: 40,
        child: AnimatedBuilder(
          animation: _phase,
          builder: (context, _) => CustomPaint(
            size: const Size(double.infinity, 40),
            painter: VoiceWavePainter(
              level: widget.listening ? normalizeVoiceLevel(widget.level) : 0,
              progress: disable || !widget.listening ? 0 : _phase.value,
              active: widget.listening,
              color: scheme.primary,
              inactiveColor: scheme.outlineVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class VoiceWavePainter extends CustomPainter {
  /// Normalised loudness 0..1.
  final double level;

  /// Wave phase 0..1 (0 = static frame).
  final double progress;
  final bool active;
  final Color color;
  final Color inactiveColor;
  static const int barCount = 15;

  const VoiceWavePainter({
    required this.level,
    required this.progress,
    required this.active,
    required this.color,
    required this.inactiveColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const barWidth = 5.0;
    const gap = 6.0;
    final totalWidth = barCount * barWidth + (barCount - 1) * gap;
    var x = (size.width - totalWidth) / 2;
    final paint = Paint()..color = active ? color : inactiveColor;
    for (var i = 0; i < barCount; i++) {
      // Centre bars react most, like a real waveform.
      final centreWeight = 1 - (i - (barCount - 1) / 2).abs() / barCount;
      final wobble =
          0.72 + 0.28 * math.sin(progress * 2 * math.pi * 2 + i * 1.35);
      final height = active
          ? (5 + level * (size.height - 8) * centreWeight * wobble)
              .clamp(5.0, size.height - 2)
              .toDouble()
          : 5.0;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, (size.height - height) / 2, barWidth, height),
        const Radius.circular(3),
      );
      canvas.drawRRect(rect, paint);
      x += barWidth + gap;
    }
  }

  @override
  bool shouldRepaint(VoiceWavePainter old) =>
      old.level != level ||
      old.progress != progress ||
      old.active != active ||
      old.color != color ||
      old.inactiveColor != inactiveColor;
}

/// 2 + 3. Pulsing rings expanding/fading around the mic while
/// listening, over a liquid Siri-like morphing gradient blob.
class VoiceListeningOrb extends StatefulWidget {
  final bool listening;
  final double level;
  const VoiceListeningOrb(
      {super.key, required this.listening, required this.level});

  @override
  State<VoiceListeningOrb> createState() => _VoiceListeningOrbState();
}

class _VoiceListeningOrbState extends State<VoiceListeningOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _phase = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400));

  void _sync() {
    final animate = !MediaQuery.disableAnimationsOf(context);
    if (animate && !_phase.isAnimating) {
      _phase.repeat();
    } else if (!animate && _phase.isAnimating) {
      _phase.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final disable = MediaQuery.disableAnimationsOf(context);
    final level = widget.listening ? normalizeVoiceLevel(widget.level) : 0.0;
    return ExcludeSemantics(
      child: SizedBox(
        width: 156,
        height: 156,
        child: AnimatedBuilder(
          animation: _phase,
          builder: (context, _) {
            final progress = disable ? 0.0 : _phase.value;
            return Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(156, 156),
                  painter: LiquidBlobPainter(
                    progress: progress,
                    level: level,
                    colors: [
                      scheme.primary,
                      scheme.secondary,
                      scheme.tertiary,
                    ],
                  ),
                ),
                if (widget.listening)
                  CustomPaint(
                    size: const Size(156, 156),
                    painter: PulseRingPainter(
                        progress: progress, color: scheme.primary),
                  ),
                Transform.scale(
                  scale: disable ? 1 : 1 + level * 0.1,
                  child: Material(
                    color: scheme.primaryContainer,
                    shape: const CircleBorder(),
                    elevation: widget.listening ? 6 : 2,
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: Icon(
                        widget.listening ? Icons.graphic_eq : Icons.mic,
                        size: 30,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Morphing blob: radius modulated by layered sines, filled with a
/// scheme-colour radial gradient (two counter-rotating layers).
class LiquidBlobPainter extends CustomPainter {
  final double progress; // 0..1 phase
  final double level; // normalised loudness 0..1
  final List<Color> colors;

  const LiquidBlobPainter({
    required this.progress,
    required this.level,
    required this.colors,
  });

  Path _blobPath(Offset centre, double baseRadius, double phase, double amp) {
    final path = Path();
    const points = 72;
    for (var i = 0; i <= points; i++) {
      final theta = i / points * 2 * math.pi;
      final r = baseRadius *
          (1 +
              amp * math.sin(3 * theta + phase) +
              amp * 0.6 * math.sin(5 * theta - phase * 1.3) +
              level * 0.1 * math.sin(2 * theta + phase));
      final p = centre + Offset(math.cos(theta) * r, math.sin(theta) * r);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final phase = progress * 2 * math.pi;
    final rect = Offset.zero & size;
    final outer = Paint()
      ..shader = RadialGradient(colors: [
        colors[0].withValues(alpha: 0.5),
        colors[1].withValues(alpha: 0.32),
        colors[2].withValues(alpha: 0.12),
      ]).createShader(rect);
    canvas.drawPath(
        _blobPath(centre, size.width * 0.36, phase, 0.09), outer);
    final inner = Paint()
      ..shader = RadialGradient(colors: [
        colors[1].withValues(alpha: 0.4),
        colors[0].withValues(alpha: 0.18),
      ]).createShader(rect);
    canvas.drawPath(
        _blobPath(centre, size.width * 0.27, -phase * 1.2, 0.11), inner);
  }

  @override
  bool shouldRepaint(LiquidBlobPainter old) =>
      old.progress != progress ||
      old.level != level ||
      old.colors.toString() != colors.toString();
}

/// Rings that expand and fade out around the mic.
class PulseRingPainter extends CustomPainter {
  final double progress; // 0..1 phase
  final Color color;
  static const int ringCount = 3;

  const PulseRingPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    for (var i = 0; i < ringCount; i++) {
      final phase = (progress + i / ringCount) % 1.0;
      final radius = 36 + phase * 40;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 - phase * 1.8
        ..color = color.withValues(alpha: (1 - phase) * 0.45);
      canvas.drawCircle(centre, radius, paint);
    }
  }

  @override
  bool shouldRepaint(PulseRingPainter old) =>
      old.progress != progress || old.color != color;
}

/// 4. Live words pop: each newly recognised word scales/fades in,
/// staggered within the batch it arrived in.
class LiveWordsPop extends StatefulWidget {
  final String text;
  final TextStyle? style;
  const LiveWordsPop({super.key, required this.text, this.style});

  @override
  State<LiveWordsPop> createState() => _LiveWordsPopState();
}

class _LiveWordsPopState extends State<LiveWordsPop> {
  int _batchStart = 0;

  List<String> _words(String text) =>
      text.trim().isEmpty ? const [] : text.trim().split(RegExp(r'\s+'));

  @override
  void didUpdateWidget(LiveWordsPop old) {
    super.didUpdateWidget(old);
    final oldCount = _words(old.text).length;
    final newCount = _words(widget.text).length;
    // Words past the old count are new and stagger in; a correction
    // (same/fewer words) does not replay the pop.
    _batchStart = newCount > oldCount ? oldCount : newCount;
  }

  @override
  Widget build(BuildContext context) {
    final words = _words(widget.text);
    final disable = MediaQuery.disableAnimationsOf(context);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 5,
      runSpacing: 4,
      children: [
        for (var i = 0; i < words.length; i++)
          if (disable)
            Text(words[i], key: ValueKey(i), style: widget.style)
          else
            _popWord(i, words[i]),
      ],
    );
  }

  Widget _popWord(int index, String word) {
    final delayMs = index >= _batchStart
        ? math.min((index - _batchStart) * 70, 350)
        : 0;
    const popMs = 380;
    final totalMs = popMs + delayMs;
    return TweenAnimationBuilder<double>(
      key: ValueKey(index),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: totalMs),
      curve: Interval(delayMs / totalMs, 1, curve: Curves.elasticOut),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0).toDouble(),
        child: Transform.translate(
          offset: Offset(0, (1 - t.clamp(0.0, 1.0)) * 8),
          child: Transform.scale(scale: 0.55 + 0.45 * t, child: child),
        ),
      ),
      child: Text(word, style: widget.style),
    );
  }
}

/// 5a. Preview card fly-in: slide + scale + 3D tilt, staggered by
/// card index.
class VoicePreviewFlyIn extends StatelessWidget {
  final int index;
  final Widget child;
  const VoicePreviewFlyIn(
      {super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final delayMs = math.min(index * 90, 450);
    const flyMs = 480;
    final totalMs = flyMs + delayMs;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: totalMs),
      curve: Interval(delayMs / totalMs, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) {
        final clamped = t.clamp(0.0, 1.0).toDouble();
        return Opacity(
          opacity: clamped,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012) // perspective
              ..translateByDouble(0, (1 - clamped) * 44, 0, 1)
              ..rotateX((1 - clamped) * -0.38)
              ..scaleByDouble(
                  0.92 + 0.08 * clamped, 0.92 + 0.08 * clamped, 1, 1),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// 5b. Amount count-up to the parsed value (Indian digit grouping).
class VoiceAmountCountUp extends StatelessWidget {
  final double amount;
  final TextStyle? style;
  const VoiceAmountCountUp({super.key, required this.amount, this.style});

  String _format(double value) {
    final decimals = amount % 1 == 0 ? 0 : 2;
    final fmt = NumberFormat.decimalPattern('en_IN')
      ..minimumFractionDigits = decimals
      ..maximumFractionDigits = decimals;
    return '₹${fmt.format(value)}';
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return Text(_format(amount), style: style);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: amount),
      duration: const Duration(milliseconds: 750),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => Text(_format(value), style: style),
    );
  }
}

/// 6. Success state: tick draws itself, confetti bursts, then the
/// sheet closes (the caller waits ~900ms; with animations disabled
/// this is a static tick and no confetti at all).
class VoiceSuccessView extends StatefulWidget {
  final int count;
  const VoiceSuccessView({super.key, required this.count});

  @override
  State<VoiceSuccessView> createState() => _VoiceSuccessViewState();
}

class _VoiceSuccessViewState extends State<VoiceSuccessView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));
  late final List<ConfettiParticle> _particles = _makeParticles();

  static List<ConfettiParticle> _makeParticles() {
    final random = math.Random(42); // deterministic burst
    return [
      for (var i = 0; i < 42; i++)
        ConfettiParticle(
          angle: random.nextDouble() * 2 * math.pi,
          speed: 60 + random.nextDouble() * 130,
          size: 4 + random.nextDouble() * 5,
          spin: (random.nextDouble() - 0.5) * 10,
          colorIndex: i % 4,
          round: i.isEven,
        ),
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) &&
        !_controller.isAnimating &&
        _controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final disable = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: 300,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (!disable)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => CustomPaint(
                    painter: ConfettiPainter(
                      progress: _controller.value,
                      particles: _particles,
                      colors: [
                        scheme.primary,
                        scheme.secondary,
                        scheme.tertiary,
                        scheme.error,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => CustomPaint(
                  size: const Size(110, 110),
                  painter: SuccessTickPainter(
                    progress: disable ? 1 : _controller.value,
                    circleColor: scheme.primary,
                    tickColor: scheme.primary,
                    fillColor: scheme.primaryContainer,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '${widget.count} '
                '${widget.count == 1 ? 'entry' : 'entries'} added',
                style: theme.textTheme.titleLarge,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Circle sweeps in, then the tick stroke draws itself.
class SuccessTickPainter extends CustomPainter {
  final double progress; // 0..1 overall
  final Color circleColor;
  final Color tickColor;
  final Color fillColor;

  const SuccessTickPainter({
    required this.progress,
    required this.circleColor,
    required this.tickColor,
    required this.fillColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.width * 0.42;
    final circleT = (progress / 0.55).clamp(0.0, 1.0).toDouble();
    final tickT = ((progress - 0.4) / 0.5).clamp(0.0, 1.0).toDouble();

    canvas.drawCircle(
        centre, radius, Paint()..color = fillColor.withValues(alpha: circleT));
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: radius),
      -math.pi / 2,
      2 * math.pi * Curves.easeOutCubic.transform(circleT),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..color = circleColor,
    );

    if (tickT <= 0) return;
    final tick = Path()
      ..moveTo(centre.dx - radius * 0.45, centre.dy + radius * 0.02)
      ..lineTo(centre.dx - radius * 0.12, centre.dy + radius * 0.38)
      ..lineTo(centre.dx + radius * 0.5, centre.dy - radius * 0.36);
    final metric = tick.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(
          0, metric.length * Curves.easeOutCubic.transform(tickT)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = tickColor,
    );
  }

  @override
  bool shouldRepaint(SuccessTickPainter old) =>
      old.progress != progress ||
      old.circleColor != circleColor ||
      old.tickColor != tickColor ||
      old.fillColor != fillColor;
}

class ConfettiParticle {
  final double angle;
  final double speed;
  final double size;
  final double spin;
  final int colorIndex;
  final bool round;
  const ConfettiParticle({
    required this.angle,
    required this.speed,
    required this.size,
    required this.spin,
    required this.colorIndex,
    required this.round,
  });
}

class ConfettiPainter extends CustomPainter {
  final double progress; // 0..1
  final List<ConfettiParticle> particles;
  final List<Color> colors;

  const ConfettiPainter({
    required this.progress,
    required this.particles,
    required this.colors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final origin = Offset(size.width / 2, size.height / 2 - 30);
    final fade = (1 - ((progress - 0.65) / 0.35).clamp(0.0, 1.0)).toDouble();
    for (final p in particles) {
      final pos = origin +
          Offset(
            math.cos(p.angle) * p.speed * progress,
            math.sin(p.angle) * p.speed * progress +
                150 * progress * progress, // gravity
          );
      final paint = Paint()
        ..color = colors[p.colorIndex % colors.length]
            .withValues(alpha: fade.clamp(0.0, 1.0).toDouble());
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(p.spin * progress);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        canvas.drawRect(
            Rect.fromCenter(
                center: Offset.zero, width: p.size, height: p.size * 0.6),
            paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter old) =>
      old.progress != progress ||
      old.particles != particles ||
      old.colors.toString() != colors.toString();
}
