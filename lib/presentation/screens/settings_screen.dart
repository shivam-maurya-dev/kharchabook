import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/currency.dart';
import '../../core/validators.dart';
import '../../data/db_helper.dart';
import '../../data/export_service.dart';
import '../../data/settings_service.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'more_screens.dart';

class SettingsScreen extends StatelessWidget {
  final AppState state;
  const SettingsScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(children: [
        SwitchListTile(
          secondary: const Icon(Icons.dark_mode),
          title: const Text('Dark mode'),
          value: state.darkMode,
          onChanged: state.setDarkMode,
        ),
        ListTile(
          leading: const Icon(Icons.currency_rupee),
          title: const Text('Currency'),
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
        const Divider(),
        ListTile(
          leading: const Icon(Icons.account_balance_wallet),
          title: const Text('Wallets & Accounts'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => WalletsScreen(state: state))),
        ),
        ListTile(
          leading: const Icon(Icons.savings),
          title: const Text('Budgets'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => BudgetsScreen(state: state))),
        ),
        ListTile(
          leading: const Icon(Icons.flag),
          title: const Text('Savings Goals'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => GoalsScreen(state: state))),
        ),
        ListTile(
          leading: const Icon(Icons.notifications),
          title: const Text('Bill Reminders'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => RemindersScreen(state: state))),
        ),
        ListTile(
          leading: const Icon(Icons.category),
          title: const Text('Categories'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => CategoriesScreen(state: state))),
        ),
        const Divider(),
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
          onTap: () => ExportService.shareBackupJson(
            txns: state.txns,
            wallets: state.wallets,
            budgets: state.budgets,
            goals: state.goals,
            reminders: state.reminders,
          ),
        ),
        ListTile(
          leading: const Icon(Icons.restore),
          title: const Text('Restore backup'),
          subtitle: const Text('Paste backup JSON content'),
          onTap: () => _restoreDialog(context),
        ),
        ListTile(
          leading: const Icon(Icons.table_chart),
          title: const Text('Export CSV'),
          onTap: () => ExportService.shareCsv(state.txns),
        ),
        const Divider(),
        const ListTile(
          leading: Icon(Icons.info_outline),
          title: Text('KharchaBook v1.0.0'),
          subtitle: Text(
              'Offline-first expense tracker by Shivam Maurya, Surat.\n'
              'Your data never leaves this phone.'),
        ),
      ]),
    );
  }

  Future<void> _pinDialog(BuildContext context) async {
    final controller = TextEditingController();
    final form = GlobalKey<FormState>();
    final action = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('PIN lock'),
        content: Form(
          key: form,
          child: TextFormField(
            controller: controller,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 4,
            validator: Validators.pin,
            decoration: const InputDecoration(labelText: 'New 4-digit PIN'),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, 'remove'),
              child: const Text('Remove PIN')),
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(c, controller.text);
              }
            },
            child: const Text('Set PIN'),
          ),
        ],
      ),
    );
    if (action == 'remove') {
      await SettingsService.setPin(null);
    } else if (action != null) {
      await SettingsService.setPin(action);
    }
    if (context.mounted && action != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(action == 'remove' ? 'PIN removed' : 'PIN set')));
    }
  }

  Future<void> _restoreDialog(BuildContext context) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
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
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Restore')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    if (!await confirmDialog(context, 'Replace all data?',
        'Current data will be replaced by the backup.')) {
      return;
    }
    try {
      final data = ExportService.parseBackup(controller.text.trim());
      await DbHelper.instance.replaceAll(
        txns: data.txns,
        wallets: data.wallets,
        budgets: data.budgets,
        goals: data.goals,
        reminders: data.reminders,
      );
      await state.refresh();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Backup restored successfully')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Invalid backup file')));
      }
    }
  }
}
