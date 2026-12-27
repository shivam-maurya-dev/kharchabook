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
import '../widgets/swipe_actions.dart';

Future<String?> _textDialog(BuildContext context, String title, String label,
    {bool number = false, String initial = ''}) async {
  final controller = TextEditingController(text: initial);
  final form = GlobalKey<FormState>();
  var submitted = false;
  final result = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      scrollable: true,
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
            if (submitted) return;
            if (form.currentState!.validate()) {
              submitted = true;
              Navigator.pop(c, controller.text.trim());
            }
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}

/// Wallet create/edit dialog: name, type and opening balance.
Future<Wallet?> _walletDialog(BuildContext context, {Wallet? existing}) {
  final name = TextEditingController(text: existing?.name ?? '');
  final opening = TextEditingController(
      text: existing == null ? '0' : existing.openingBalance.toString());
  var type = existing?.type ?? 'Cash';
  final form = GlobalKey<FormState>();
  var submitted = false;
  return showDialog<Wallet>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setLocal) => AlertDialog(
        scrollable: true,
        title: Text(existing == null ? 'New wallet' : 'Edit wallet'),
        content: Form(
          key: form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: name,
              validator: (v) => Validators.required(v, 'Wallet name'),
              decoration: const InputDecoration(labelText: 'Wallet name'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: type,
              decoration: const InputDecoration(labelText: 'Type'),
              items: const ['Cash', 'Bank', 'UPI', 'Card']
                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
              onChanged: (v) => setLocal(() => type = v ?? 'Cash'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: opening,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: (v) =>
                  (v == null || double.tryParse(v.trim()) == null)
                      ? 'Enter a valid number'
                      : null,
              decoration:
                  const InputDecoration(labelText: 'Opening balance'),
            ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (submitted || !form.currentState!.validate()) return;
              submitted = true;
              Navigator.pop(
                  c,
                  Wallet(
                    id: existing?.id,
                    name: name.text.trim(),
                    type: type,
                    openingBalance: double.parse(opening.text.trim()),
                  ));
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  ).whenComplete(() {
    name.dispose();
    opening.dispose();
  });
}

// ---------------- Wallets ----------------
class WalletsScreen extends StatelessWidget {
  final AppState state;

  /// v2.10.0: when shown as a bottom tab, show the hamburger and keep
  /// the add-wallet button / list clear of the Liquid Glass bar.
  final VoidCallback? onMenu;
  final bool embedded;
  const WalletsScreen(
      {super.key, required this.state, this.onMenu, this.embedded = false});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: state, builder: (context, _) => _build(context));
  Widget _build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          leading: embedded
              ? IconButton(icon: const Icon(Icons.menu), tooltip: 'Menu', onPressed: onMenu)
              : null,
          title: const Text('Wallets & Accounts')),
      floatingActionButton: Padding(
        padding: EdgeInsets.only(
            bottom: embedded ? bottomClearance(context, tabBar: true) - 96 : 0),
        child: FloatingActionButton(
        onPressed: () async {
          final w = await _walletDialog(context);
          if (w == null) return;
          if (state.wallets.any((x) => x.name == w.name)) {
            if (context.mounted) {
              AppToast.warning(
                  context, 'A wallet with this name already exists');
            }
            return;
          }
          try {
            await state.addWallet(w);
            if (context.mounted) {
              AppToast.success(context, 'Wallet added');
            }
          } catch (e) {
            if (context.mounted) showErrorToast(context, e);
          }
        },
        child: const Icon(Icons.add),
        ),
      ),
      body: state.wallets.isEmpty
          ? const EmptyState(title: 'No wallets', subtitle: 'Add Cash, Bank or UPI.')
          : ListView(
              padding: EdgeInsets.only(
                  bottom: bottomClearance(context, tabBar: embedded) + 64),
              children: state.wallets.map((w) {
                final bal = state.walletBalance(w);
                Future<void> edit() async {
                  final edited = await _walletDialog(context, existing: w);
                  if (edited == null) return;
                  if (edited.name != w.name &&
                      state.wallets.any((x) => x.name == edited.name)) {
                    if (context.mounted) {
                      AppToast.warning(
                          context, 'A wallet with this name already exists');
                    }
                    return;
                  }
                  try {
                    await state.updateWallet(edited, w.name);
                    if (context.mounted) {
                      AppToast.success(context, 'Wallet updated');
                    }
                  } catch (e) {
                    if (context.mounted) showErrorToast(context, e);
                  }
                }

                Future<void> delete() async {
                  if (state.wallets.length <= 1) {
                    AppToast.warning(
                        context, 'At least one wallet is required');
                    return;
                  }
                  if (state.walletInUse(w.name)) {
                    AppToast.warning(
                        context, 'Wallet has transactions, cannot delete');
                    return;
                  }
                  if (await confirmDialog(context, 'Delete wallet?',
                      'Delete "${w.name}"? You can undo for a few seconds.')) {
                    await state.deleteWallet(w.id!);
                    if (context.mounted) {
                      showUndoToast(
                          context, 'Wallet deleted', () => state.addWallet(w));
                    }
                  }
                }

                void view() => showDetailSheet(
                      context,
                      title: w.name,
                      subtitle: w.type,
                      rows: [
                        ('Type', w.type),
                        ('Opening balance', state.money(w.openingBalance)),
                        ('Current balance', state.money(bal)),
                      ],
                      onEdit: edit,
                      onDelete: delete,
                    );
                return SwipeActionRow(
                  key: ValueKey('wallet-${w.id ?? w.name}'),
                  actions: viewEditDeleteActions(context,
                      onView: view, onEdit: edit, onDelete: delete),
                  child: Card(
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
                      subtitle: Text(
                          '${w.type} • Opening ${state.money(w.openingBalance)}'),
                      trailing: Text(state.money(bal),
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: bal < 0 ? Colors.red : Colors.green)),
                    ),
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
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: state, builder: (context, _) => _build(context));
  Widget _build(BuildContext context) {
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
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottomClearance(context) + 64),
              children: current.map((b) {
                final spent = state.spentForBudget(b);
                final usage = Calculations.budgetUsage(spent, b.limit);
                final over = Calculations.isOverBudget(spent, b.limit);
                final near = Calculations.isNearBudget(spent, b.limit);
                Future<void> edit() async {
                  final amount = await _textDialog(
                      context, '${b.category} budget', 'Monthly limit',
                      number: true, initial: b.limit.toString());
                  if (amount != null) {
                    await state.saveBudget(Budget(
                      id: b.id,
                      category: b.category,
                      limit: double.parse(amount),
                      month: b.month,
                      year: b.year,
                    ));
                    if (context.mounted) {
                      AppToast.success(context, 'Budget updated');
                    }
                  }
                }

                Future<void> delete() async {
                  if (await confirmDialog(context, 'Delete budget?',
                      'Delete ${b.category} budget?')) {
                    await state.deleteBudget(b.id!);
                    if (context.mounted) {
                      showUndoToast(context, 'Budget deleted',
                          () => state.saveBudget(b));
                    }
                  }
                }

                void view() => showDetailSheet(
                      context,
                      title: '${b.category} budget',
                      subtitle: DateFormat('MMMM yyyy')
                          .format(DateTime(b.year, b.month)),
                      rows: [
                        ('Category', b.category),
                        ('Monthly limit', state.money(b.limit)),
                        ('Spent', state.money(spent)),
                        (
                          'Remaining',
                          state.money(
                              (b.limit - spent).clamp(0, double.infinity).toDouble())
                        ),
                        ('Usage', '${(usage * 100).toStringAsFixed(0)}%'),
                        (
                          'Status',
                          over
                              ? 'Over budget'
                              : near
                                  ? 'Near limit'
                                  : 'On track'
                        ),
                      ],
                      onEdit: edit,
                      onDelete: delete,
                    );
                return SwipeActionRow(
                  key: ValueKey('budget-${b.id ?? b.category}'),
                  actions: viewEditDeleteActions(context,
                      onView: view, onEdit: edit, onDelete: delete),
                  child: Card(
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
                                Chip(
                                    label: const Text('Over budget'),
                                    backgroundColor: Theme.of(context)
                                        .colorScheme
                                        .errorContainer)
                              else if (near)
                                const Chip(label: Text('Near limit')),
                            ]),
                            LinearProgressIndicator(
                              value: usage.clamp(0, 1).toDouble(),
                              color: over
                                  ? Theme.of(context).colorScheme.error
                                  : near
                                      ? Colors.orange
                                      : Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                                '${state.money(spent)} of ${state.money(b.limit)}'),
                          ]),
                    ),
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
      if (context.mounted) AppToast.success(context, 'Budget added');
    }
  }
}

// ---------------- Goals ----------------
class GoalsScreen extends StatelessWidget {
  final AppState state;
  const GoalsScreen({super.key, required this.state});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: state, builder: (context, _) => _build(context));
  Widget _build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Savings Goals')),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final goal = await showDialog<SavingsGoal>(
            context: context,
            builder: (_) => const GoalStepperDialog(),
          );
          if (goal != null) {
            await state.saveGoal(goal);
            if (context.mounted) AppToast.success(context, 'Goal added');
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
              padding: EdgeInsets.fromLTRB(16, 16, 16, bottomClearance(context) + 64),
              children: state.goals.map((g) {
                Future<void> edit() async {
                  final name = await _textDialog(
                      context, 'Edit goal', 'Goal name',
                      initial: g.name);
                  if (name == null || name.isEmpty || !context.mounted) return;
                  final target = await _textDialog(
                      context, 'Edit goal', 'Target amount',
                      number: true, initial: g.target.toString());
                  if (target == null) return;
                  await state.saveGoal(SavingsGoal(
                    id: g.id,
                    name: name,
                    target: double.parse(target),
                    saved: g.saved,
                    deadline: g.deadline,
                  ));
                  if (context.mounted) {
                    AppToast.success(context, 'Goal updated');
                  }
                }

                Future<void> delete() async {
                  if (await confirmDialog(
                      context, 'Delete goal?', 'Delete "${g.name}"?')) {
                    await state.deleteGoal(g.id!);
                    if (context.mounted) {
                      showUndoToast(
                          context,
                          'Goal deleted',
                          () => state.saveGoal(SavingsGoal(
                                name: g.name,
                                target: g.target,
                                saved: g.saved,
                                deadline: g.deadline,
                              )));
                    }
                  }
                }

                void view() => showDetailSheet(
                      context,
                      title: g.name,
                      subtitle: '${(g.progress * 100).toStringAsFixed(0)}% saved',
                      rows: [
                        ('Target', state.money(g.target)),
                        ('Saved', state.money(g.saved)),
                        ('Remaining', state.money(g.remaining)),
                        ('Progress', '${(g.progress * 100).toStringAsFixed(0)}%'),
                        (
                          'Deadline',
                          g.deadline == null
                              ? 'No deadline'
                              : DateFormat('dd MMM yyyy').format(g.deadline!)
                        ),
                      ],
                      onEdit: edit,
                      onDelete: delete,
                    );
                return SwipeActionRow(
                  key: ValueKey('goal-${g.id ?? g.name}'),
                  actions: viewEditDeleteActions(context,
                      onView: view, onEdit: edit, onDelete: delete),
                  child: Card(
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
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: state, builder: (context, _) => _build(context));
  Widget _build(BuildContext context) {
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
            if (context.mounted) {
              AppToast.success(context, 'Reminder added');
            }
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
              padding: EdgeInsets.only(bottom: bottomClearance(context) + 64),
              children: state.reminders.map((r) {
                Future<void> edit() async {
                  final title = await _textDialog(
                      context, 'Edit bill', 'Bill name',
                      initial: r.title);
                  if (title == null || title.isEmpty || !context.mounted) {
                    return;
                  }
                  final amount = await _textDialog(
                      context, 'Edit bill', 'Amount',
                      number: true, initial: r.amount.toString());
                  if (amount == null || !context.mounted) return;
                  final due = await showDatePicker(
                    context: context,
                    initialDate: r.dueDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (due == null) return;
                  await state.saveReminder(BillReminder(
                    id: r.id,
                    title: title,
                    amount: double.parse(amount),
                    dueDate: due,
                    isPaid: r.isPaid,
                    recurrence: r.recurrence,
                  ));
                  if (context.mounted) {
                    AppToast.success(context, 'Reminder updated');
                  }
                }

                Future<void> delete() async {
                  if (await confirmDialog(context, 'Delete reminder?',
                      'Delete "${r.title}"?')) {
                    await state.deleteReminder(r);
                    if (context.mounted) {
                      showUndoToast(
                          context,
                          'Reminder deleted',
                          () => state.saveReminder(BillReminder(
                                title: r.title,
                                amount: r.amount,
                                dueDate: r.dueDate,
                                isPaid: r.isPaid,
                                recurrence: r.recurrence,
                              )));
                    }
                  }
                }

                void view() => showDetailSheet(
                      context,
                      title: r.title,
                      subtitle: r.isPaid
                          ? 'Paid'
                          : r.isOverdue
                              ? 'Overdue'
                              : 'Upcoming',
                      rows: [
                        ('Amount', state.money(r.amount)),
                        ('Due date', DateFormat('dd MMM yyyy').format(r.dueDate)),
                        ('Status', r.isPaid ? 'Paid' : 'Unpaid'),
                        ('Recurrence', r.recurrence),
                      ],
                      onEdit: edit,
                      onDelete: delete,
                    );
                return SwipeActionRow(
                  key: ValueKey('reminder-${r.id ?? r.title}'),
                  actions: viewEditDeleteActions(context,
                      onView: view, onEdit: edit, onDelete: delete),
                  child: ListTile(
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
                        onChanged: (v) async {
                          try {
                            await state.setReminderPaid(r, v ?? false);
                            if ((v ?? false) && context.mounted) {
                              AppToast.success(
                                  context,
                                  r.recurrence == 'none'
                                      ? 'Bill paid, expense recorded'
                                      : 'Bill paid, expense recorded, next bill scheduled');
                            }
                          } catch (e) {
                            if (context.mounted) showErrorToast(context, e);
                          }
                        },
                      ),
                    ]),
                  ),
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
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: state, builder: (context, _) => _build(context));
  Widget _build(BuildContext context) {
    void cannotChange() {
      AppToast.warning(context, 'Built-in category cannot be changed');
    }

    Widget builtIn(CategoryInfo c, String kind) {
      void view() => showDetailSheet(
            context,
            title: c.name,
            subtitle: '$kind category',
            rows: [
              ('Name', c.name),
              ('Type', kind),
              ('Source', 'Built-in'),
            ],
            onEdit: cannotChange,
            onDelete: cannotChange,
          );
      return SwipeActionRow(
        key: ValueKey('category-$kind-${c.name}'),
        actions: viewEditDeleteActions(context,
            onView: view, onEdit: cannotChange, onDelete: cannotChange),
        child: ListTile(
          leading: Icon(c.icon, color: c.color),
          title: Text(c.name),
        ),
      );
    }

    Widget custom(String c) {
      Future<void> edit() async {
        final name = await _textDialog(context, 'Rename category', 'Name',
            initial: c);
        if (name == null || name.isEmpty || name == c) return;
        try {
          await state.renameCustomCategory(c, name);
          if (context.mounted) {
            AppToast.success(context, 'Category updated');
          }
        } catch (e) {
          if (context.mounted) showErrorToast(context, e);
        }
      }

      Future<void> delete() async {
        if (await confirmDialog(
            context, 'Delete category?', 'Delete "$c"?')) {
          await state.deleteCustomCategory(c);
          if (context.mounted) {
            showUndoToast(
                context, 'Category deleted', () => state.addCustomCategory(c));
          }
        }
      }

      void view() => showDetailSheet(
            context,
            title: c,
            subtitle: 'Custom category',
            rows: [
              ('Name', c),
              ('Type', 'Custom'),
              ('Source', 'Custom'),
            ],
            onEdit: edit,
            onDelete: delete,
          );
      return SwipeActionRow(
        key: ValueKey('category-custom-$c'),
        actions: viewEditDeleteActions(context,
            onView: view, onEdit: edit, onDelete: delete),
        child: ListTile(
          leading: const Icon(Icons.label),
          title: Text(c),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final name = await _textDialog(context, 'New category', 'Name');
          if (name != null && name.isNotEmpty) {
            await state.addCustomCategory(name);
            if (context.mounted) {
              AppToast.success(context, 'Category added');
            }
          }
        },
        child: const Icon(Icons.add),
      ),
      body: ListView(padding: EdgeInsets.only(bottom: bottomClearance(context) + 64), children: [
        const ListTile(title: Text('Expense', style: TextStyle(fontWeight: FontWeight.bold))),
        ...expenseCategories.map((c) => builtIn(c, 'Expense')),
        const ListTile(title: Text('Income', style: TextStyle(fontWeight: FontWeight.bold))),
        ...incomeCategories.map((c) => builtIn(c, 'Income')),
        if (state.customCategories.isNotEmpty) ...[
          const ListTile(title: Text('Custom', style: TextStyle(fontWeight: FontWeight.bold))),
          ...state.customCategories.map(custom),
        ],
      ]),
    );
  }
}

/// Goal creation as a 3-step Stepper (name -> target -> deadline),
/// replacing the old chain of separate dialogs. Each step validates
/// before Continue; Back returns without losing typed values.
class GoalStepperDialog extends StatefulWidget {
  const GoalStepperDialog();
  @override
  State<GoalStepperDialog> createState() => GoalStepperDialogState();
}

class GoalStepperDialogState extends State<GoalStepperDialog> {
  final _name = TextEditingController();
  final _target = TextEditingController();
  final _nameForm = GlobalKey<FormState>();
  final _targetForm = GlobalKey<FormState>();
  int _step = 0;
  DateTime? _deadline;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  bool get _stepValid => switch (_step) {
        0 => _nameForm.currentState?.validate() ?? false,
        1 => _targetForm.currentState?.validate() ?? false,
        _ => true,
      };

  void _continue() {
    if (!_stepValid) return;
    if (_step < 2) {
      setState(() => _step++);
    } else {
      Navigator.pop(
          context,
          SavingsGoal(
            name: _name.text.trim(),
            target: double.parse(_target.text.trim()),
            deadline: _deadline,
          ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('New goal'),
      content: SizedBox(
        width: double.maxFinite,
        child: Stepper(
          currentStep: _step,
          onStepTapped: (i) {
            if (i < _step || _stepValid) setState(() => _step = i);
          },
          onStepContinue: _continue,
          onStepCancel: () {
            if (_step > 0) {
              setState(() => _step--);
            } else {
              Navigator.pop(context);
            }
          },
          controlsBuilder: (context, details) => Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Row(children: [
              FilledButton(
                onPressed: details.onStepContinue,
                child: Text(_step == 2 ? 'Create goal' : 'Continue'),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: details.onStepCancel,
                child: Text(_step == 0 ? 'Cancel' : 'Back'),
              ),
            ]),
          ),
          steps: [
            Step(
              title: const Text('Goal name'),
              isActive: _step >= 0,
              state: _step > 0 ? StepState.complete : StepState.indexed,
              content: Form(
                key: _nameForm,
                child: TextFormField(
                  controller: _name,
                  autofocus: true,
                  validator: (v) => Validators.required(v, 'Goal name'),
                  decoration: const InputDecoration(
                      labelText: 'Goal name',
                      hintText: 'Phone, bike, trip...'),
                ),
              ),
            ),
            Step(
              title: const Text('Target amount'),
              isActive: _step >= 1,
              state: _step > 1 ? StepState.complete : StepState.indexed,
              content: Form(
                key: _targetForm,
                child: TextFormField(
                  controller: _target,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  validator: Validators.amount,
                  decoration:
                      const InputDecoration(labelText: 'Target amount'),
                ),
              ),
            ),
            Step(
              title: const Text('Deadline (optional)'),
              isActive: _step >= 2,
              content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_deadline == null
                        ? 'No deadline set'
                        : 'By ${DateFormat('dd MMM yyyy').format(_deadline!)}'),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_month_outlined),
                        label: const Text('Pick date'),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _deadline ??
                                DateTime.now().add(const Duration(days: 90)),
                            firstDate: DateTime.now(),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) {
                            setState(() => _deadline = picked);
                          }
                        },
                      ),
                      if (_deadline != null)
                        TextButton(
                          onPressed: () => setState(() => _deadline = null),
                          child: const Text('Clear'),
                        ),
                    ]),
                  ]),
            ),
          ],
        ),
      ),
    );
  }
}
