import 'package:flutter/material.dart';
import '../../core/ui_style.dart';
import '../screens/features_screens.dart';
import '../screens/mega_screens.dart';
import '../screens/more_screens.dart';
import '../state/app_state.dart';
import 'profile_avatar.dart';
import 'swipe_actions.dart';

/// Hamburger (3-line) side menu: every feature lives here, sliding in
/// from the left. The bottom bar is Home, History, centre Add,
/// Reports, Wallets, Settings — the five tabs are in the drawer too
/// (Wallets also stays under Money below). Settings
/// itself now holds only settings — features moved here.
class AppDrawer extends StatefulWidget {
  final AppState state;
  /// Custom-overlay close (animated drawer in MainShell). When null,
  /// falls back to Navigator.pop (Scaffold drawer).
  final VoidCallback? onClose;
  final double width;

  /// Currently selected bottom-tab index (0 Home, 1 History,
  /// 2 Reports, 3 Wallets, 4 Settings), highlighted in the drawer.
  final int selectedTab;

  /// Switch the bottom tab (drawer closes first).
  final ValueChanged<int> onSelectTab;

  const AppDrawer({
    super.key,
    required this.state,
    required this.selectedTab,
    required this.onSelectTab,
    this.onClose,
    this.width = 304,
  });
  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  AppState get state => widget.state;
  int get selectedTab => widget.selectedTab;
  void _close(BuildContext context) =>
      widget.onClose != null ? widget.onClose!() : Navigator.pop(context);

  void _tab(BuildContext context, int index) {
    _close(context);
    widget.onSelectTab(index);
  }

  void _push(BuildContext context, Widget screen) {
    final navigator = Navigator.of(context);
    _close(context);
    navigator.push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    var stagger = 0;
    Widget section(String title) => Appear(index: stagger++, child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(title,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: scheme.primary, fontWeight: FontWeight.bold)),
        ));
    Widget tabItem(int index, IconData icon, String label) =>
        Appear(index: stagger++, child: ListTile(
          leading: Icon(icon),
          title: Text(label),
          selected: selectedTab == index,
          selectedTileColor: scheme.primaryContainer,
          onTap: () => _tab(context, index),
        ));
    Widget feature(IconData icon, String label, String subtitle, Widget screen) =>
        Appear(index: stagger++, child: ListTile(
          leading: Icon(icon, color: scheme.primary),
          title: Text(label),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _push(context, screen),
        ));

    final ext = UiStyleTheme.of(context);
    return SizedBox(
      width: widget.width,
      child: Container(
      decoration: ext.isOriginal
          ? BoxDecoration(
              color: scheme.surface,
              borderRadius:
                  const BorderRadius.horizontal(right: Radius.circular(24)),
            )
          : BoxDecoration(
              color: ext.surfaceGradient == null ? ext.surfaceColor : null,
              gradient: ext.surfaceGradient,
              borderRadius: BorderRadius.horizontal(
                  right: Radius.circular(ext.cardRadius)),
              border: ext.borderWidth > 0
                  ? Border(
                      right: BorderSide(
                          color: ext.borderColor, width: ext.borderWidth))
                  : null,
              boxShadow: ext.shadows(scheme, strong: true),
            ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
        child: Column(children: [
          Appear(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [scheme.primaryContainer, scheme.secondaryContainer],
                ),
                borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(ext.isOriginal ? 24 : ext.cardRadius)),
                border: !ext.isOriginal && ext.borderWidth > 0
                    ? Border(
                        bottom: BorderSide(
                            color: ext.borderColor, width: ext.borderWidth))
                    : null,
                boxShadow: ext.isOriginal ? null : ext.shadows(scheme),
              ),
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    ProfileAvatar(
                      name: state.profileName,
                      photoPath: state.profilePhotoPath,
                      radius: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Hello,',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                      color: scheme.onPrimaryContainer)),
                          Text(
                              state.profileName.isEmpty
                                  ? 'KharchaBook'
                                  : state.profileName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                      color: scheme.onPrimaryContainer,
                                      fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Text(state.t('totalBalance'),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.onPrimaryContainer)),
                  Text(state.money(state.totalBalance),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(
                              color: scheme.onPrimaryContainer,
                              fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
            tabItem(0, Icons.home, state.t('home')),
            tabItem(1, Icons.list, state.t('history')),
            tabItem(2, Icons.pie_chart, state.t('reports')),
            tabItem(3, Icons.account_balance_wallet, state.t('walletsTab')),
            const Divider(),
            section(state.t('moreFeatures')),
            feature(Icons.auto_awesome, state.t('allFeatures'),
                'Backup, import, forecast, GST & more',
                MegaHubScreen(state: state)),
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
              ],
            ),
          ),
          const Divider(height: 1),
          tabItem(4, Icons.settings, state.t('settings')),
          Padding(
            padding: EdgeInsets.fromLTRB(
                16, 4, 16, MediaQuery.paddingOf(context).bottom + 12),
            child: Row(children: [
              Icon(Icons.account_balance_wallet,
                  size: 16, color: scheme.outline),
              const SizedBox(width: 6),
              Flexible(
                child: Text('KharchaBook v2.20.0',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            ]),
          ),
        ]),
      ),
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
