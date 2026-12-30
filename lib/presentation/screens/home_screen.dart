import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/calculations.dart';
import '../../domain/transaction.dart';
import '../state/app_state.dart';
import '../widgets/app_drawer.dart';
import '../widgets/common.dart';
import '../widgets/ui_patterns.dart';
import '../widgets/swipe_actions.dart';
import '../widgets/voice_entry_sheet.dart';
import '../widgets/draggable_mic_button.dart';
import '../widgets/profile_avatar.dart';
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
      // Side Add button (speed dial), just above the glass tab bar.
      floatingActionButton: Padding(
        padding: EdgeInsets.only(
            bottom: bottomClearance(context, tabBar: true) - 96),
        child: SpeedDialFab(
          label: state.t('add'),
          actions: [
            SpeedDialAction(
                icon: Icons.arrow_upward,
                label: state.t('expense'),
                onTap: () => _openAdd(context, TxnType.expense)),
            SpeedDialAction(
                icon: Icons.arrow_downward,
                label: state.t('income'),
                onTap: () => _openAdd(context, TxnType.income)),
            SpeedDialAction(
                icon: Icons.swap_horiz,
                label: state.t('transfer'),
                onTap: () => _openAdd(context, TxnType.transfer)),
          ],
        ),
      ),
      appBar: AppBar(
        leading: MenuButton(onPressed: onMenu),
        // Profile header: round photo + "Hello," / user name.
        // Name/photo are changed only from Settings; tapping here
        // does nothing. Falls back to the app name when unset.
        titleSpacing: 0,
        title: Row(children: [
          ProfileAvatar(
            name: state.profileName,
            photoPath: state.profilePhotoPath,
            radius: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Hello,',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  state.profileName.isEmpty
                      ? 'KharchaBook'
                      : state.profileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ]),
      ),
      body: Stack(children: [
        Positioned.fill(
            child: state.loading
                ? const HomeSkeleton()
                : RefreshIndicator(
        onRefresh: state.refresh,
        child: ListView(
            padding: EdgeInsets.fromLTRB(16, 16, 16,
                bottomClearance(context, tabBar: true) + 16),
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
          const SizedBox(height: 8),
        ]),
                )),
        // Mic button: drag it anywhere, tap opens voice entry.
        // bottomReserve keeps it clear of the glass tab bar.
        Positioned.fill(
          child: DraggableMicButton(
            bottomReserve: bottomClearance(context, tabBar: true) - 24,
            onTap: () => showVoiceEntrySheet(context, state),
          ),
        ),
      ]),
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
