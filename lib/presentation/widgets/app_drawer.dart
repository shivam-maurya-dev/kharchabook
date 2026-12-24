import 'package:flutter/material.dart';
import '../screens/features_screens.dart';
import '../screens/more_screens.dart';
import '../state/app_state.dart';

/// Hamburger (3-line) side menu: every feature lives here, sliding in
/// from the left. The bottom bar stays as it was (Home, History,
/// Reports, Settings) and those four are in the drawer too. Settings
/// itself now holds only settings — features moved here.
class AppDrawer extends StatelessWidget {
  final AppState state;

  /// Currently selected bottom-tab index (0 Home, 1 History,
  /// 2 Reports, 3 Settings), highlighted in the drawer.
  final int selectedTab;

  /// Switch the bottom tab (drawer closes first).
  final ValueChanged<int> onSelectTab;

  const AppDrawer({
    super.key,
    required this.state,
    required this.selectedTab,
    required this.onSelectTab,
  });

  void _tab(BuildContext context, int index) {
    Navigator.pop(context); // close drawer
    onSelectTab(index);
  }

  void _push(BuildContext context, Widget screen) {
    final navigator = Navigator.of(context);
    navigator.pop(); // close drawer
    navigator.push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(title,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: scheme.primary, fontWeight: FontWeight.bold)),
        );
    Widget tabItem(int index, IconData icon, String label) => ListTile(
          leading: Icon(icon),
          title: Text(label),
          selected: selectedTab == index,
          selectedTileColor: scheme.primaryContainer,
          onTap: () => _tab(context, index),
        );
    Widget feature(IconData icon, String label, String subtitle, Widget screen) =>
        ListTile(
          leading: Icon(icon, color: scheme.primary),
          title: Text(label),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _push(context, screen),
        );

    return Drawer(
      child: SafeArea(
        child: ListView(cacheExtent: 2000,
          padding: EdgeInsets.zero,
          children: [
            Container(
              width: double.infinity,
              color: scheme.primaryContainer,
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.account_balance_wallet,
                        color: scheme.onPrimaryContainer),
                    const SizedBox(width: 8),
                    Expanded(child: Text('KharchaBook', overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(
                                color: scheme.onPrimaryContainer,
                                fontWeight: FontWeight.bold))),
                  ]),
                  const SizedBox(height: 12),
                  Text(state.t('totalBalance'),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.onPrimaryContainer)),
                  Text(state.money(state.totalBalance),
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(
                              color: scheme.onPrimaryContainer,
                              fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            tabItem(0, Icons.home, state.t('home')),
            tabItem(1, Icons.list, state.t('history')),
            tabItem(2, Icons.pie_chart, state.t('reports')),
            const Divider(),
            section(state.t('moreFeatures')),
            feature(Icons.people, state.t('udhaar'), 'Lent / borrowed ledger',
                UdhaarScreen(state: state)),
            feature(Icons.group, state.t('split'), 'Split with friends',
                SplitScreen(state: state)),
            feature(Icons.credit_card, state.t('cardsEmi'),
                'Cards, EMI, subscriptions, net worth',
                CardsScreen(state: state)),
            feature(Icons.calendar_month, state.t('calendar'),
                'Expenses by day', CalendarScreen(state: state)),
            feature(Icons.bookmark, state.t('templates'),
                'Fast-entry templates', TemplatesScreen(state: state)),
            const Divider(),
            section('Paise / Money'),
            feature(Icons.account_balance_wallet, state.t('wallets'),
                'Bank, cash, UPI wallets', WalletsScreen(state: state)),
            feature(Icons.savings, state.t('budgets'), 'Monthly limits',
                BudgetsScreen(state: state)),
            feature(Icons.flag, state.t('goals'), 'Savings goals',
                GoalsScreen(state: state)),
            feature(Icons.notifications, state.t('reminders'),
                'Bill due reminders', RemindersScreen(state: state)),
            feature(Icons.category, state.t('categories'),
                'Expense / income categories',
                CategoriesScreen(state: state)),
            const Divider(),
            tabItem(3, Icons.settings, state.t('settings')),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

/// The 3-line hamburger button for a main tab's app bar. Opens the
/// shell drawer (the tab screens have their own Scaffold, so the
/// shell passes its drawer opener down).
class MenuButton extends StatelessWidget {
  final VoidCallback? onPressed;
  const MenuButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    if (onPressed == null) return const SizedBox.shrink();
    return IconButton(
      icon: const Icon(Icons.menu),
      tooltip: 'Menu',
      onPressed: onPressed,
    );
  }
}
