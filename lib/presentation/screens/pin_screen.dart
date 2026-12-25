import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/platform_services.dart';
import '../../data/settings_service.dart';
import '../widgets/common.dart';
import '../widgets/domino_pin.dart';

/// Unlock screen shown on launch / after backgrounding when a PIN is set.
///
/// The PIN boxes stand like dominoes: a correct PIN topples them one by
/// one and then unlocks; a wrong PIN stops the chain at the second box,
/// turns the boxes red with a shake, and resets for another try.
/// Wrong attempts are limited; after 5 failures unlock is blocked
/// 5 minutes (enforced in [SettingsService]).
class PinScreen extends StatefulWidget {
  final VoidCallback onUnlocked;
  const PinScreen({super.key, required this.onUnlocked});
  @override
  State<PinScreen> createState() => _PinScreenState();
}

enum _Phase { entering, checking, success, failure }

class _PinScreenState extends State<PinScreen> {
  String _digits = '';
  String? _error;
  _Phase _phase = _Phase.entering;
  bool _biometric = false;
  bool _tryingBiometric = false;
  String? _biometricError;
  bool _unlockSent = false;

  @override
  void initState() {
    super.initState();
    // After first frame: calling local_auth in initState (activity not
    // yet resumed) fails silently on Android and no prompt ever shows.
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryBiometric());
  }

  Future<void> _tryBiometric() async {
    _biometric = await SettingsService.biometric();
    if (!_biometric || !mounted || _tryingBiometric) return;
    setState(() {
      _tryingBiometric = true;
      _biometricError = null;
    });
    final result = await PlatformServices.biometricUnlock();
    if (!mounted) return;
    setState(() {
      _tryingBiometric = false;
      // Surface the reason instead of failing silently.
      _biometricError = result.ok ? null : result.error;
    });
    if (result.ok) _unlock();
  }

  void _unlock() {
    if (_unlockSent) return;
    _unlockSent = true;
    widget.onUnlocked();
  }

  void _onDigit(String digit) {
    if (_phase != _Phase.entering || _digits.length >= 4) return;
    HapticFeedback.selectionClick();
    setState(() {
      _digits += digit;
      _error = null;
    });
    if (_digits.length == 4) _check();
  }

  void _onBackspace() {
    if (_phase != _Phase.entering || _digits.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _digits = _digits.substring(0, _digits.length - 1));
  }

  Future<void> _check() async {
    setState(() => _phase = _Phase.checking);
    final lockout = await SettingsService.pinLockoutSeconds();
    if (!mounted) return;
    if (lockout > 0) {
      // Locked out: no attempt is consumed, but the dominoes still
      // refuse (red shake) so the refusal is visible, not silent.
      HapticFeedback.heavyImpact();
      setState(() {
        _error = 'Too many wrong attempts. Try again in '
            '${(lockout / 60).ceil()} minute(s).';
        _phase = _Phase.failure;
      });
      return;
    }
    final ok = await SettingsService.verifyPin(_digits);
    if (!mounted) return;
    if (ok) {
      HapticFeedback.mediumImpact();
      setState(() {
        _error = null;
        _phase = _Phase.success;
      });
      // _onAnimationComplete unlocks once the dominoes have fallen.
    } else {
      final left = await SettingsService.pinAttemptsLeft();
      final locked = await SettingsService.pinLockoutSeconds();
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() {
        _error = locked > 0
            ? 'Too many wrong attempts. Locked for 5 minutes.'
            : 'Wrong PIN. $left attempt(s) left.';
        _phase = _Phase.failure;
      });
    }
  }

  void _onAnimationComplete() {
    if (!mounted) return;
    if (_phase == _Phase.success) {
      _unlock();
    } else if (_phase == _Phase.failure) {
      setState(() {
        _digits = '';
        _phase = _Phase.entering;
      });
    }
  }

  Future<void> _forgot() async {
    final ok = await confirmDialog(
      context,
      'Forgot PIN?',
      'Warning: resetting removes the PIN lock only. Your data stays, '
          'but anyone with this phone can then open the app. '
          'Set a new PIN immediately after unlocking.',
    );
    if (!ok || !mounted) return;
    await SettingsService.resetPin();
    _unlock();
  }

  DominoPinState get _dominoState => switch (_phase) {
        _Phase.success => DominoPinState.success,
        _Phase.failure => DominoPinState.failure,
        _ => DominoPinState.entering,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final busy = _phase != _Phase.entering;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 22, 18, 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: scheme.shadow.withValues(alpha: 0.14),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Text(
                            switch (_phase) {
                              _Phase.checking => 'Checking...',
                              _Phase.success => 'Welcome back!',
                              _Phase.failure => 'Wrong PIN',
                              _Phase.entering => 'Enter the 4-digit PIN',
                            },
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(
                                  color: _phase == _Phase.failure
                                      ? const Color(0xFFDC2626)
                                      : _phase == _Phase.success
                                          ? const Color(0xFF16A34A)
                                          : const Color(0xFF1F2937),
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _phase == _Phase.success
                                ? 'Dominoes down — unlocking'
                                : 'The pendulum knocks your PIN over',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                    color: const Color(0xFF6B7280)),
                          ),
                          DominoPinBoxes(
                            filledCount: _digits.length,
                            digits: _digits,
                            state: _dominoState,
                            onAnimationComplete: _onAnimationComplete,
                          ),
                        ],
                      ),
                    ),
                    // Reserved height so the keypad never jumps when an
                    // error appears.
                    SizedBox(
                      height: 52,
                      child: Center(
                        child: _error == null
                            ? null
                            : Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: scheme.error),
                              ),
                      ),
                    ),
                    DominoPinKeypad(
                      onDigit: _onDigit,
                      onBackspace: _onBackspace,
                      enabled: !busy,
                      onFingerprint: _biometric ? _tryBiometric : null,
                      fingerprintBusy: _tryingBiometric,
                    ),
                    if (_biometricError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          _biometricError!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: scheme.error),
                        ),
                      ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: busy ? null : _forgot,
                      child: const Text('Forgot PIN?'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
