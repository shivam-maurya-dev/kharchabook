import 'package:flutter/material.dart';
import '../../core/validators.dart';
import '../../data/settings_service.dart';

/// Unlock screen shown on launch when a PIN is set.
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

  Future<void> _check() async {
    if (!_form.currentState!.validate()) return;
    final saved = await SettingsService.pin();
    if (_pin.text == saved) {
      widget.onUnlocked();
    } else {
      setState(() => _error = 'Wrong PIN, try again');
    }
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
                  decoration: InputDecoration(
                    labelText: '4-digit PIN',
                    errorText: _error,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: _check, child: const Text('Unlock')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
