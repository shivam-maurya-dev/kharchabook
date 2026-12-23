import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/calculations.dart';
import '../../core/validators.dart';
import '../../domain/budget.dart';
import '../../domain/category.dart';
import '../../domain/goal.dart';
import '../../domain/reminder.dart';
import '../../domain/wallet.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

Future<String?> _textDialog(BuildContext context, String title, String label,
    {bool number = false, String initial = ''}) {
  final controller = TextEditingController(text: initial);
  final form = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Form(
        key: form,
        child: TextFormField(
          controller: controller,
          keyboardType:
              number ? const TextInputType.numberWithOptions(decimal: true) : null,
          validator: number
              ? Validators.amount
              : (v) => Validators.required(v, label),
          decoration: InputDecoration(labelText: label),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              Navigator.pop(c, controller.text.trim());
            }
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

// ---------------- Wallets ----------------
class WalletsScreen extends StatelessWidget {
  final AppState state;
  const WalletsScreen({super.key, required this.state});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Wallets & Accounts')),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final name = await _textDialog(context, 'New wallet', 'Wallet name');
          if (name != null && name.isNotEmpty) {
            await state.addWallet(Wallet(name: name, type: 'Cash'));
          }
        },
        child: const Icon(Icons.add),
      ),
      body: state.wallets.isEmpty
          ? const EmptyState(title: 'No wallets', subtitle: 'Add Cash, Bank or UPI.')
          : ListView(
              children: state.wallets.map((w) {
                final bal = state.walletBalance(w);
                return Card(
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: ListTile(
                    leading: Icon(
                      w.type == 'Bank'
                          ? Icons.account_balance
                          : w.type == 'UPI'
                              ? Icons.phone_android
                              : Icons.payments,
                      size: 32,
                    ),
                    title: Text(w.name,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(w.type),
                    trailing: Text(state.money(bal),
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: bal < 0 ? Colors.red : Colors.green)),
                  ),
                );
              }).toList(),
            ),
    );
  }
}

// ---------------- Budgets ----------------
class BudgetsScreen extends StatelessWidget {
  final AppState state;
  const BudgetsScreen({super.key, required this.state});
  @override
  Widget build(BuildContext context) {
    final current = state.budgets
        .where((b) => b.month == state.now.month && b.year == state.now.year)
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Budgets')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addBudget(context),
        child: const Icon(Icons.add),
      ),
      body: current.isEmpty
          ? const EmptyState(
              icon: Icons.savings_outlined,
              title: 'No budget this month',
              subtitle: 'Set an overall or per-category monthly limit.')
          : ListView(
              padding: const EdgeInsets.all(16),
              children: current.map((b) {
                final spent = state.spentForBudget(b);
                final usage = Calculations.budgetUsage(spent, b.limit);
                final over = Calculations.isOverBudget(spent, b.limit);
                final near = Calculations.isNearBudget(spent, b.limit);
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                                child: Text(b.category,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold))),
                            if (over)
                              const Chip(
                                  label: Text('Over budget'),
                                  backgroundColor: Colors.redAccent)
                            else if (near)
                              const Chip(label: Text('Near limit')),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => state.deleteBudget(b.id!),
                            ),
                          ]),
                          LinearProgressIndicator(
                            value: usage.clamp(0, 1).toDouble(),
                            color: over
                                ? Colors.red
                                : near
                                    ? Colors.orange
                                    : Colors.green,
                          ),
                          const SizedBox(height: 8),
                          Text(
                              '${state.money(spent)} of ${state.money(b.limit)}'),
                        ]),
                  ),
                );
              }).toList(),
            ),
    );
  }

  Future<void> _addBudget(BuildContext context) async {
    String category = 'Overall';
    final categories = [
      'Overall',
      ...expenseCategories.map((c) => c.name),
      ...state.customCategories,
    ];
    final chosen = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Budget for'),
        children: categories
            .map((cat) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(c, cat),
                  child: Text(cat),
                ))
            .toList(),
      ),
    );
    if (chosen == null || !context.mounted) return;
    category = chosen;
    final amount =
        await _textDialog(context, '$category budget', 'Monthly limit', number: true);
    if (amount != null) {
      await state.saveBudget(Budget(
        category: category,
        limit: double.parse(amount),
        month: state.now.month,
        year: state.now.year,
      ));
    }
  }
}

// ---------------- Goals ----------------
class GoalsScreen extends StatelessWidget {
  final AppState state;
  const GoalsScreen({super.key, required this.state});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Savings Goals')),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final name = await _textDialog(context, 'New goal', 'Goal name');
          if (name == null || !context.mounted) return;
          final target =
              await _textDialog(context, name, 'Target amount', number: true);
          if (target != null) {
            await state.saveGoal(
                SavingsGoal(name: name, target: double.parse(target)));
          }
        },
        child: const Icon(Icons.add),
      ),
      body: state.goals.isEmpty
          ? const EmptyState(
              icon: Icons.flag_outlined,
              title: 'No goals yet',
              subtitle: 'Save for a phone, bike, trip or emergency fund.')
          : ListView(
              padding: const EdgeInsets.all(16),
              children: state.goals.map((g) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                                child: Text(g.name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold))),
                            Text('${(g.progress * 100).toStringAsFixed(0)}%'),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => state.deleteGoal(g.id!),
                            ),
                          ]),
                          LinearProgressIndicator(value: g.progress),
                          const SizedBox(height: 8),
                          Text(
                              '${state.money(g.saved)} saved of ${state.money(g.target)} • ${state.money(g.remaining)} left'),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              icon: const Icon(Icons.add),
                              label: const Text('Add savings'),
                              onPressed: () async {
                                final amt = await _textDialog(
                                    context, 'Add to ${g.name}', 'Amount',
                                    number: true);
                                if (amt != null) {
                                  await state.saveGoal(g.copyWith(
                                      saved: g.saved + double.parse(amt)));
                                }
                              },
                            ),
                          ),
                        ]),
                  ),
                );
              }).toList(),
            ),
    );
  }
}

// ---------------- Reminders ----------------
class RemindersScreen extends StatelessWidget {
  final AppState state;
  const RemindersScreen({super.key, required this.state});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bill Reminders')),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final title = await _textDialog(context, 'New bill', 'Bill name');
          if (title == null || !context.mounted) return;
          final amount =
              await _textDialog(context, title, 'Amount', number: true);
          if (amount == null || !context.mounted) return;
          final due = await showDatePicker(
            context: context,
            initialDate: DateTime.now().add(const Duration(days: 7)),
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          );
          if (due != null) {
            await state.saveReminder(BillReminder(
              title: title,
              amount: double.parse(amount),
              dueDate: due,
            ));
          }
        },
        child: const Icon(Icons.add),
      ),
      body: state.reminders.isEmpty
          ? const EmptyState(
              icon: Icons.notifications_none,
              title: 'No bill reminders',
              subtitle: 'Add rent, recharge, EMI or electricity bills.')
          : ListView(
              children: state.reminders.map((r) {
                return ListTile(
                  leading: Icon(
                    r.isPaid ? Icons.check_circle : Icons.notifications_active,
                    color: r.isPaid
                        ? Colors.green
                        : r.isOverdue
                            ? Colors.red
                            : Colors.orange,
                  ),
                  title: Text(r.title,
                      style: TextStyle(
                          decoration:
                              r.isPaid ? TextDecoration.lineThrough : null)),
                  subtitle: Text(
                      '${DateFormat('dd MMM yyyy').format(r.dueDate)} • ${r.recurrence}'
                      '${r.isOverdue ? ' • OVERDUE' : ''}'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(state.money(r.amount),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    Checkbox(
                      value: r.isPaid,
                      onChanged: (v) =>
                          state.saveReminder(r.copyWith(isPaid: v ?? false)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => state.deleteReminder(r.id!),
                    ),
                  ]),
                );
              }).toList(),
            ),
    );
  }
}

// ---------------- Categories ----------------
class CategoriesScreen extends StatelessWidget {
  final AppState state;
  const CategoriesScreen({super.key, required this.state});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final name = await _textDialog(context, 'New category', 'Name');
          if (name != null && name.isNotEmpty) {
            await state.addCustomCategory(name);
          }
        },
        child: const Icon(Icons.add),
      ),
      body: ListView(children: [
        const ListTile(title: Text('Expense', style: TextStyle(fontWeight: FontWeight.bold))),
        ...expenseCategories.map((c) => ListTile(
              leading: Icon(c.icon, color: c.color),
              title: Text(c.name),
            )),
        const ListTile(title: Text('Income', style: TextStyle(fontWeight: FontWeight.bold))),
        ...incomeCategories.map((c) => ListTile(
              leading: Icon(c.icon, color: c.color),
              title: Text(c.name),
            )),
        if (state.customCategories.isNotEmpty) ...[
          const ListTile(title: Text('Custom', style: TextStyle(fontWeight: FontWeight.bold))),
          ...state.customCategories.map((c) => ListTile(
                leading: const Icon(Icons.label),
                title: Text(c),
              )),
        ],
      ]),
    );
  }
}
