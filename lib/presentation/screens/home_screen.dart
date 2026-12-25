import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/calculations.dart';
import '../state/app_state.dart';
import '../widgets/app_drawer.dart';
import '../widgets/common.dart';
import '../widgets/liquid_glass_tab_bar.dart';
import '../widgets/ui_patterns.dart';
import '../../domain/transaction.dart';
import 'add_transaction_screen.dart';

class HomeScreen extends StatelessWidget {
  final AppState state;
  final VoidCallback onSeeAll;
  final VoidCallback? onMenu;
  const HomeScreen(
      {super.key, required this.state, required this.onSeeAll, this.onMenu});

  @override
  Widget build(BuildContext context) {
    final recent = state.txns.take(8).toList();
    final overallBudget = state.budgets.where((b) =>
        b.category == 'Overall' &&
        b.month == state.now.month &&
        b.year == state.now.year);
    return Scaffold(
      appBar: AppBar(
          leading: MenuButton(onPressed: onMenu),
          title: const Text('KharchaBook')),
      // Lifted clear of the floating Liquid Glass tab bar.
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: kLiquidGlassBarClearance - 16),
        child: SpeedDialFab(
        label: state.t('add'),
        actions: [
          SpeedDialAction(
            icon: Icons.arrow_upward,
            label: 'Expense',
            onTap: () => _openAdd(context, TxnType.expense),
          ),
          SpeedDialAction(
            icon: Icons.arrow_downward,
            label: 'Income',
            onTap: () => _openAdd(context, TxnType.income),
          ),
          SpeedDialAction(
            icon: Icons.swap_horiz,
            label: 'Transfer',
            onTap: () => _openAdd(context, TxnType.transfer),
          ),
          SpeedDialAction(
            icon: Icons.document_scanner_outlined,
            label: 'Scan bill',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) =>
                      AddTransactionScreen(state: state, autoScan: true)),
            ),
          ),
        ],
        ),
      ),
      body: state.loading
          ? const HomeSkeleton()
          : RefreshIndicator(
        onRefresh: state.refresh,
        child: ListView(
            padding: const EdgeInsets.fromLTRB(
                16, 16, 16, kLiquidGlassBarClearance + 72),
            children: [
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(state.t('totalBalance'),
                      style: Theme.of(context).textTheme.bodyMedium),
                  Text(state.money(state.totalBalance),
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _mini(context, '${state.t('income')} • ${DateFormat('MMM').format(state.now)}',
                          state.money(state.monthIncome), Colors.green),
                      _mini(context, '${state.t('expense')} • ${DateFormat('MMM').format(state.now)}',
                          state.money(state.monthExpense), Colors.red),
                      _mini(context, state.t('saved'),
                          state.money(state.monthBalance),
                          Theme.of(context).colorScheme.primary),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (state.overallBudgetLimit > 0) ...[
            const SizedBox(height: 12),
            Card(child: ListTile(
              leading: Icon(Icons.shield_outlined,
                  color: Theme.of(context).colorScheme.primary),
              title: Text(state.t('safeToSpend')),
              trailing: Text(state.money(state.safeToSpend),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              subtitle: Text(state.rollover > 0
                  ? 'Includes rollover ${state.money(state.rollover)}'
                  : 'Per day till salary day'),
            )),
          ],
          if (overallBudget.isNotEmpty) ...[
            const SizedBox(height: 12),
            _budgetAlert(context, overallBudget.first.limit),
          ],
          if (state.upcomingBills.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(state.t('upcomingBills'),
                style: Theme.of(context).textTheme.titleMedium),
            ...state.upcomingBills.take(3).map((r) => ListTile(
                  leading: Icon(Icons.notifications_active,
                      color: r.isOverdue ? Colors.red : Colors.orange),
                  title: Text(r.title),
                  subtitle: Text(r.isOverdue
                      ? 'Overdue • ${DateFormat('dd MMM').format(r.dueDate)}'
                      : 'Due ${DateFormat('dd MMM').format(r.dueDate)}'),
                  trailing: Text(state.money(r.amount),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                )),
          ],
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(state.t('recent'),
                style: Theme.of(context).textTheme.titleMedium),
            TextButton(onPressed: onSeeAll, child: Text(state.t('seeAll'))),
          ]),
          if (recent.isEmpty)
            EmptyState(
              icon: Icons.receipt_long_outlined,
              title: state.t('noTransactions'),
              subtitle: state.t('noTransactionsSub'),
            )
          else
            ...recent.map((t) => TxnTile(
                  txn: t,
                  money: state.money,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            AddTransactionScreen(state: state, existing: t)),
                  ),
                )),
          const SizedBox(height: 80),
        ]),
            ),
    );
  }

  void _openAdd(BuildContext context, TxnType type) => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) =>
                AddTransactionScreen(state: state, initialType: type)),
      );

  Widget _mini(BuildContext c, String label, String value, Color color) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: Theme.of(c).textTheme.bodySmall),
        Text(value,
            style: TextStyle(fontWeight: FontWeight.bold, color: color)),
      ]);

  Widget _budgetAlert(BuildContext context, double limit) {
    final spent = state.monthExpense;
    final usage = Calculations.budgetUsage(spent, limit);
    final over = Calculations.isOverBudget(spent, limit);
    final near = Calculations.isNearBudget(spent, limit);
    return Card(
      color: over
          ? Theme.of(context).colorScheme.errorContainer
          : near
              ? Colors.orange.withValues(alpha: .12)
              : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(over || near ? Icons.warning_amber : Icons.savings,
                color: over
                    ? Theme.of(context).colorScheme.error
                    : near
                        ? Colors.orange
                        : Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Text(
              over
                  ? state.t('budgetExceeded')
                  : near
                      ? state.t('budgetAlmostFull')
                      : state.t('monthlyBudget'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ]),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: usage.clamp(0, 1).toDouble(),
            color: over
                  ? Theme.of(context).colorScheme.error
                  : near
                      ? Colors.orange
                      : Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 8),
          Text('${state.money(spent)} of ${state.money(limit)} used'),
        ]),
      ),
    );
  }
}
