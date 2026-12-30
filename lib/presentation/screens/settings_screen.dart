import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import '../../core/app_strings.dart';
import '../../core/app_theme.dart';
import '../../core/currency.dart';
import '../../core/validators.dart';
import '../../data/db_helper.dart';
import '../../data/export_service.dart';
import '../../data/platform_services.dart';
import '../../data/settings_service.dart';
import '../state/app_state.dart';
import '../widgets/app_drawer.dart';
import '../widgets/common.dart';
import '../widgets/swipe_actions.dart';
import '../widgets/domino_pin.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/update_dialog.dart';
import 'legal_screen.dart';
import 'photo_crop_screen.dart';
import 'theme_picker_screen.dart';
import 'ui_style_picker_screen.dart';

class SettingsScreen extends StatelessWidget {
  final AppState state;
  final VoidCallback? onMenu;
  const SettingsScreen({super.key, required this.state, this.onMenu});

  /// Turning biometric ON verifies everything that used to fail silently:
  /// a PIN must exist (fingerprint shows on the PIN screen), a fingerprint
  /// must be enrolled on the phone, and a real prompt must succeed.
  Future<void> _toggleBiometric(BuildContext context, bool v) async {
    if (!v) {
      await state.setBiometric(false);
      return;
    }
    void tell(String msg) {
      if (context.mounted) {
        final lower = msg.toLowerCase();
        if (lower.contains('wrong') ||
            lower.contains('could not') ||
            lower.contains('failed')) {
          AppToast.error(context, msg);
        } else if (lower.contains('first') ||
            lower.contains('set a pin') ||
            lower.contains('not ')) {
          AppToast.warning(context, msg);
        } else {
          AppToast.success(context, msg);
        }
      }
    }

    if (!await SettingsService.hasPin()) {
      tell('Set a PIN first (PIN lock below) — fingerprint unlock '
          'appears on the PIN screen.');
      return;
    }
    final status = await PlatformServices.biometricStatus();
    if (!status.ok) {
      tell(status.error ?? 'Fingerprint is not available on this phone.');
      return;
    }
    final result = await PlatformServices.biometricUnlock();
    if (!result.ok) {
      tell(result.error ?? 'Fingerprint check failed. Not turned on.');
      return;
    }
    await state.setBiometric(true);
    tell('Biometric unlock is ON. It will appear on the PIN screen.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          leading: MenuButton(onPressed: onMenu),
          title: Text(state.t('settings'))),
      body: ListView(
          padding:
              EdgeInsets.only(bottom: bottomClearance(context, tabBar: true)),
          children: [
        // ---- Profile (name + photo, changed only from here) ----
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text('Profile',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.bold)),
        ),
        ListTile(
          leading: ProfileAvatar(
            name: state.profileName,
            photoPath: state.profilePhotoPath,
            radius: 24,
          ),
          title: Text(state.profileName.isEmpty
              ? 'Your name'
              : state.profileName),
          subtitle: const Text('Shown on Home. Tap to edit name.'),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _editProfileName(context),
        ),
        ListTile(
          leading: const Icon(Icons.photo_camera_outlined),
          title: Text(state.profilePhotoPath == null
              ? 'Add profile photo'
              : 'Change profile photo'),
          subtitle: const Text('Choose from gallery, then crop'),
          onTap: () => _changeProfilePhoto(context),
        ),
        if (state.profilePhotoPath != null)
          ListTile(
            leading: const Icon(Icons.hide_image_outlined),
            title: const Text('Remove profile photo'),
            onTap: () async {
              await state.removeProfilePhoto();
              if (context.mounted) {
                AppToast.success(context, 'Profile photo removed');
              }
            },
          ),
        const Divider(),
        SwitchListTile(
          secondary: const Icon(Icons.dark_mode),
          title: Text(state.t('darkMode')),
          value: state.darkMode,
          onChanged: state.setDarkMode,
        ),
        ListTile(
          leading: Icon(Icons.palette,
              color: Theme.of(context).colorScheme.primary),
          title: const Text('App theme'),
          subtitle: Text(
              '${state.themePresetId == 'default' ? 'Default' : state.themePreset.name} • '
              'Default + ${AppTheme.presets.length} themes'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
                radius: 12, backgroundColor: state.themePreset.seed),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right),
          ]),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(
                  builder: (_) => ThemePickerScreen(state: state))),
        ),
        ListTile(
          leading: Icon(Icons.style,
              color: Theme.of(context).colorScheme.primary),
          title: const Text('UI style'),
          subtitle: Text('${state.uiStyle.name} • Default + 15 styles'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(
                  builder: (_) => UiStylePickerScreen(state: state))),
        ),
        ListTile(
          leading: Icon(Icons.text_fields,
              color: Theme.of(context).colorScheme.primary),
          title: const Text('Text design (font)'),
          subtitle: Text('${state.font.family} • Default + 20 text designs'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(
                  builder: (_) => FontPickerScreen(state: state))),
        ),
        ListTile(
          leading: const Icon(Icons.currency_rupee),
          title: Text(state.t('currency')),
          trailing: DropdownButton<String>(
            value: state.currency.code,
            items: currencies
                .map((c) => DropdownMenuItem(
                    value: c.code, child: Text('${c.code} ${c.symbol}')))
                .toList(),
            onChanged: (v) {
              if (v != null) state.setCurrency(v);
            },
          ),
        ),
        ListTile(
          leading: const Icon(Icons.language),
          title: Text(state.t('language')),
          trailing: DropdownButton<String>(
            value: state.language,
            items: AppStrings.supported.entries
                .map((e) =>
                    DropdownMenuItem(value: e.key, child: Text(e.value)))
                .toList(),
            onChanged: (v) {
              if (v != null) state.setLanguage(v);
            },
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.visibility_off),
          title: const Text('Hide balances'),
          value: state.hideBalances,
          onChanged: state.setHideBalances,
        ),
        SwitchListTile(
          secondary: const Icon(Icons.fingerprint),
          title: const Text('Biometric unlock'),
          subtitle: const Text(
              'Fingerprint / face on the PIN screen (PIN stays as fallback)'),
          value: state.biometric,
          onChanged: (v) => _toggleBiometric(context, v),
        ),
        ListTile(
          leading: const Icon(Icons.calendar_month),
          title: const Text('Salary day (month starts)'),
          trailing: DropdownButton<int>(
            value: state.salaryDay,
            items: [for (var d in [1,5,7,10,15,20,25,28]) DropdownMenuItem(value: d, child: Text('$d'))],
            onChanged: (v) { if (v != null) state.setSalaryDay(v); },
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.replay),
          title: const Text('Budget rollover'),
          subtitle: const Text('Unused budget carries to next month'),
          value: state.budgetRollover,
          onChanged: state.setBudgetRollover,
        ),
        ListTile(
          leading: const Icon(Icons.lock),
          title: const Text('PIN lock'),
          subtitle: const Text('Set, change or remove 4-digit PIN'),
          onTap: () => _pinDialog(context),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.backup),
          title: const Text('Backup (JSON)'),
          subtitle: const Text('Share / save a full backup file'),
          onTap: () async {
            try {
              await ExportService.shareBackupJson(
                txns: state.backupTxns,
                wallets: state.wallets,
                budgets: state.budgets,
                goals: state.goals,
                reminders: state.reminders,
                customCategories: state.customCategories,
                settings: {
                  'dark': state.darkMode,
                  'currency': state.currency.code,
                  'language': state.language, 'hideBalances': state.hideBalances, 'salaryDay': state.salaryDay,
                  'themePreset': state.themePresetId,
                  'fontId': state.fontId,
                  'uiStyle': state.uiStyleId,
                  'profileName': state.profileName,
                },
                featureRows: state.features,
              );
            } catch (e) {
              if (context.mounted) showErrorToast(context, e);
            }
          },
        ),
        ListTile(
          leading: const Icon(Icons.restore),
          title: const Text('Restore backup'),
          subtitle: const Text('Choose backup file or paste JSON'),
          onTap: () => _restoreOptions(context),
        ),
        ListTile(
          leading: const Icon(Icons.table_chart),
          title: const Text('Export CSV'),
          onTap: () async {
            try {
              await ExportService.shareCsv(state.txns);
            } catch (e) {
              if (context.mounted) showErrorToast(context, e);
            }
          },
        ),
        ListTile(
          leading: const Icon(Icons.upload_file),
          title: const Text('Import CSV'),
          subtitle: const Text('Add transactions from a KharchaBook CSV'),
          onTap: () => _importCsv(context),
        ),
        const Divider(),
        ListTile(
          leading: Icon(Icons.privacy_tip_outlined,
              color: Theme.of(context).colorScheme.primary),
          title: const Text('Privacy Policy'),
          subtitle: const Text('Your data stays on this phone'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const PrivacyPolicyScreen())),
        ),
        ListTile(
          leading: Icon(Icons.description_outlined,
              color: Theme.of(context).colorScheme.primary),
          title: const Text('Terms and Conditions'),
          subtitle: const Text('Rules for using KharchaBook'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const TermsScreen())),
        ),
        ListTile(
          leading: Icon(Icons.system_update,
              color: Theme.of(context).colorScheme.primary),
          title: const Text('Check for updates'),
          subtitle: const Text('See if a new KharchaBook version is ready'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => checkAndShowUpdate(context, manual: true),
        ),
        const ListTile(
          leading: Icon(Icons.info_outline),
          title: Text('KharchaBook v2.20.0'),
          subtitle: Text(
              'Offline-first expense tracker.\n'
              'Your data never leaves this phone.'),
        ),
      ]),
    );
  }

Future<void> _editProfileName(BuildContext context) async {
    final controller = TextEditingController(text: state.profileName);
    final saved = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Name',
            hintText: 'Shown on Home',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Save')),
        ],
      ),
    );
    final name = controller.text;
    controller.dispose();
    if (saved != true || !context.mounted) return;
    await state.setProfileName(name);
    if (context.mounted) AppToast.success(context, 'Name saved');
  }

  /// Gallery -> crop screen (drag + pinch, circle frame) -> save.
  Future<void> _changeProfilePhoto(BuildContext context) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2048,
        maxHeight: 2048,
      );
      if (picked == null || !context.mounted) return;
      final cropped = await Navigator.push<Uint8List>(
        context,
        MaterialPageRoute(
            builder: (_) => PhotoCropScreen(imagePath: picked.path)),
      );
      if (cropped == null || !context.mounted) return;
      await state.setProfilePhoto(cropped);
      if (context.mounted) {
        AppToast.success(context, 'Profile photo saved');
      }
    } catch (e) {
      if (context.mounted) showErrorToast(context, e);
    }
  }

Future<void> _pinDialog(BuildContext context) async {
    final hasPin = await SettingsService.hasPin();
    if (!context.mounted) return;
    final oldC = TextEditingController();
    final newC = TextEditingController();
    final form = GlobalKey<FormState>();
    var submitted = false;
    // Domino boxes mirror the new PIN; setting a first PIN topples them
    // before the dialog closes (changing one still verifies the current
    // PIN after close, so no success animation is shown for that path).
    var dominoState = DominoPinState.entering;
    final action = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setDialogState) => AlertDialog(
          scrollable: true,
          title: const Text('PIN lock'),
          content: Form(
            key: form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DominoPinBoxes(
                filledCount: newC.text.length,
                digits: newC.text,
                state: dominoState,
                boxWidth: 40,
                onAnimationComplete: () {
                  if (c.mounted && dominoState == DominoPinState.success) {
                    Navigator.pop(c, 'set:${oldC.text}:${newC.text}');
                  }
                },
              ),
              const SizedBox(height: 16),
              if (hasPin)
                TextFormField(
                  controller: oldC,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  validator: Validators.pin,
                  decoration: const InputDecoration(labelText: 'Current PIN'),
                ),
              TextFormField(
                controller: newC,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                onChanged: (_) => setDialogState(() {}),
                validator: (v) =>
                    (v == null || v.isEmpty) ? null : Validators.pin(v),
                decoration: InputDecoration(
                    labelText:
                        hasPin ? 'New PIN (blank = keep)' : 'New 4-digit PIN'),
              ),
            ]),
          ),
          actions: [
            if (hasPin)
              TextButton(
                  onPressed: () {
                    if (submitted) return;
                    if (form.currentState!.validate()) {
                      submitted = true;
                      Navigator.pop(c, 'remove:${oldC.text}');
                    }
                  },
                  child: const Text('Remove PIN')),
            TextButton(
                onPressed: submitted ? null : () => Navigator.pop(c),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (submitted) return;
                if (!hasPin && Validators.pin(newC.text) != null) {
                  form.currentState!.validate();
                  return;
                }
                if (form.currentState!.validate()) {
                  submitted = true;
                  if (!hasPin && newC.text.length == 4) {
                    // Topple, then onAnimationComplete pops the dialog.
                    setDialogState(
                        () => dominoState = DominoPinState.success);
                  } else {
                    Navigator.pop(c, 'set:${oldC.text}:${newC.text}');
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    final oldPin = oldC.text;
    oldC.dispose();
    newC.dispose();
    if (action == null || !context.mounted) return;
    try {
      if (hasPin && !await SettingsService.verifyPin(oldPin)) {
        if (context.mounted) {
          AppToast.error(context, 'Current PIN is wrong');
        }
        return;
      }
      if (action.startsWith('remove')) {
        await SettingsService.setPin(null);
      } else {
        final newPin = action.split(':').last;
        if (newPin.isNotEmpty) await SettingsService.setPin(newPin);
      }
      if (context.mounted) {
        AppToast.success(
            context, action.startsWith('remove') ? 'PIN removed' : 'PIN saved');
      }
    } catch (e) {
      if (context.mounted) showErrorToast(context, e);
    }
  }

  Future<String?> _pickTextFile(List<String> extensions) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: extensions,
      withData: true,
    );
    final file = result?.files.single;
    if (file == null) return null;
    if (file.bytes != null) return utf8.decode(file.bytes!);
    if (file.path != null) return File(file.path!).readAsString();
    return null;
  }

  Future<void> _restoreOptions(BuildContext context) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.folder_open),
            title: const Text('Choose backup file (.json)'),
            onTap: () => Navigator.pop(c, 'file'),
          ),
          ListTile(
            leading: const Icon(Icons.content_paste),
            title: const Text('Paste backup JSON'),
            onTap: () => Navigator.pop(c, 'paste'),
          ),
        ]),
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'file') {
      try {
        final content = await _pickTextFile(['json']);
        if (content != null && context.mounted) {
          await _restoreFromContent(context, content);
        }
      } catch (e) {
        if (context.mounted) showErrorToast(context, e);
      }
    } else {
      await _restoreDialog(context);
    }
  }

  Future<void> _restoreFromContent(BuildContext context, String content) async {
    // Validate FIRST: a wrong/damaged file must never wipe current data.
    final BackupData data;
    try {
      data = ExportService.parseBackup(content.trim());
    } on FormatException catch (e) {
      if (context.mounted) {
        AppToast.error(context, e.message);
      }
      return;
    }
    if (!context.mounted) return;
    if (!await confirmDialog(
        context,
        'Replace all data?',
        'Backup has ${data.txns.length} transactions, ${data.wallets.length} '
            'wallets, ${data.budgets.length} budgets. Current data will be replaced.')) {
      return;
    }
    try {
      await DbHelper.instance.replaceAll(
        txns: data.txns,
        wallets: data.wallets,
        budgets: data.budgets,
        goals: data.goals,
        reminders: data.reminders,
        customCategories: data.customCategories,
        featureRows: data.featureRows,
      );
      final st = data.settings;
      if (st['dark'] is bool) await state.setDarkMode(st['dark'] as bool);
      if (st['currency'] is String) {
        await state.setCurrency(st['currency'] as String);
      }
      if (st['language'] is String) {
        await state.setLanguage(st['language'] as String);
      }
      if (st['themePreset'] is String) {
        await state.setThemePreset(st['themePreset'] as String);
      }
      if (st['fontId'] is String) {
        await state.setFont(st['fontId'] as String);
      }
      if (st['uiStyle'] is String) {
        await state.setUiStyle(st['uiStyle'] as String);
      }
      if (st['profileName'] is String) {
        await state.setProfileName(st['profileName'] as String);
      }
      await state.refresh();
      if (context.mounted) {
        AppToast.success(context, 'Backup restored successfully');
      }
    } catch (e) {
      if (context.mounted) showErrorToast(context, e);
    }
  }

  Future<void> _importCsv(BuildContext context) async {
    try {
      final content = await _pickTextFile(['csv']);
      if (content == null || !context.mounted) return;
      final parsed = ExportService.parseCsv(content);
      if (!await confirmDialog(
          context,
          'Import CSV?',
          '${parsed.txns.length} transactions will be added'
              '${parsed.skipped > 0 ? ', ${parsed.skipped} invalid rows skipped' : ''}.')) {
        return;
      }
      await state.importTxns(parsed.txns);
      if (context.mounted) {
        AppToast.success(
            context, 'Imported ${parsed.txns.length} transactions');
      }
    } on FormatException catch (e) {
      if (context.mounted) {
        AppToast.error(context, e.message);
      }
    } catch (e) {
      if (context.mounted) showErrorToast(context, e);
    }
  }

  Future<void> _restoreDialog(BuildContext context) async {
    final controller = TextEditingController();
    var submitted = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: const Text('Restore backup'),
        content: TextField(
          controller: controller,
          maxLines: 8,
          decoration: const InputDecoration(
            hintText: 'Paste the full backup JSON here',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final data = await Clipboard.getData('text/plain');
              controller.text = data?.text ?? '';
            },
            child: const Text('Paste from clipboard'),
          ),
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () {
                if (submitted) return;
                submitted = true;
                Navigator.pop(c, true);
              },
              child: const Text('Restore')),
        ],
      ),
    );
    final content = controller.text;
    controller.dispose();
    if (ok != true || !context.mounted) return;
    await _restoreFromContent(context, content);
  }
}
