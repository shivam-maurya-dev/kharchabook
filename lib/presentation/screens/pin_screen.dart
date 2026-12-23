import 'package:flutter/material.dart';
import '../../core/validators.dart';
import '../../data/platform_services.dart';
import '../../data/settings_service.dart';
import '../widgets/common.dart';

/// Unlock screen shown on launch / after backgrounding when a PIN is set.
/// Wrong attempts are limited; after 5 failures unlock is blocked 5 minutes.
class PinScreen extends StatefulWidget {
  final VoidCallback onUnlocked;
  const PinScreen({super.key, required this.onUnlocked});
  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  final _form = GlobalKey<FormState>();
  final _pin = TextEditingController();
  String? _error;
  bool _checking = false;
  bool _biometric = false;
  @override
  void initState() {
    super.initState();
    _tryBiometric();
  }
  Future<void> _tryBiometric() async {
    _biometric = await SettingsService.biometric();
    if (!_biometric || !mounted) return;
    setState(() {});
    if (await PlatformServices.biometricUnlock() && mounted) {
      widget.onUnlocked();
    }
  }

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_checking || !_form.currentState!.validate()) return;
    setState(() => _checking = true);
    try {
      final lockout = await SettingsService.pinLockoutSeconds();
      if (lockout > 0) {
        setState(() => _error =
            'Too many wrong attempts. Try again in ${(lockout / 60).ceil()} minute(s).');
        return;
      }
      if (await SettingsService.verifyPin(_pin.text)) {
        widget.onUnlocked();
      } else {
        final left = await SettingsService.pinAttemptsLeft();
        final locked = await SettingsService.pinLockoutSeconds();
        setState(() => _error = locked > 0
            ? 'Too many wrong attempts. Locked for 5 minutes.'
            : 'Wrong PIN. $left attempt(s) left.');
        _pin.clear();
      }
    } finally {
      if (mounted) setState(() => _checking = false);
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
    if (!ok) return;
    await SettingsService.resetPin();
    widget.onUnlocked();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Form(
            key: _form,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock,
                    size: 72, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 24),
                Text('Enter PIN',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _pin,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  textAlign: TextAlign.center,
                  validator: Validators.pin,
                  onFieldSubmitted: (_) => _check(),
                  decoration: InputDecoration(
                    labelText: '4-digit PIN',
                    errorText: _error,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                    onPressed: _checking ? null : _check,
                    child: const Text('Unlock')),
                if (_biometric)
                  OutlinedButton.icon(
                      onPressed: _tryBiometric,
                      icon: const Icon(Icons.fingerprint),
                      label: const Text('Use fingerprint')),
                TextButton(
                    onPressed: _forgot, child: const Text('Forgot PIN?')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
