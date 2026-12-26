import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/presentation/widgets/liquid_glass_tab_bar.dart';

const _tabs = [
  LiquidGlassTab(icon: Icons.home, label: 'Home'),
  LiquidGlassTab(icon: Icons.list, label: 'History'),
  LiquidGlassTab(icon: Icons.pie_chart, label: 'Reports'),
  LiquidGlassTab(icon: Icons.account_balance_wallet, label: 'Wallets'),
  LiquidGlassTab(icon: Icons.settings, label: 'Settings'),
];

Widget _app(int index, ValueChanged<int> onSelected,
        {bool dark = false, VoidCallback? onCenterTap}) =>
    MaterialApp(
      theme: ThemeData(
          brightness: dark ? Brightness.dark : Brightness.light,
          useMaterial3: true),
      home: Scaffold(
        extendBody: true,
        body: const Center(child: Text('page')),
        bottomNavigationBar: LiquidGlassTabBar(
          selectedIndex: index,
          onSelected: onSelected,
          tabs: _tabs,
          onCenterTap: onCenterTap,
        ),
      ),
    );

void main() {
  testWidgets('renders all five tabs with icons and labels', (tester) async {
    await tester.pumpWidget(_app(0, (_) {}));
    for (final label in ['Home', 'History', 'Reports', 'Wallets', 'Settings']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byIcon(Icons.home), findsOneWidget);
    expect(find.byIcon(Icons.settings), findsOneWidget);
    // Frosted glass: the pill blurs what scrolls underneath it.
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('tapping a tab reports its index', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
        StatefulBuilder(builder: (context, setState) {
      return _app(selected, (i) => setState(() => selected = i));
    }));
    await tester.tap(find.text('Reports'));
    await tester.pump();
    expect(selected, 2);
    // Let the liquid bubble finish travelling.
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.text('Wallets'));
    await tester.pump();
    expect(selected, 3);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pump();
    expect(selected, 4);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.text('Home'));
    await tester.pump();
    expect(selected, 0);
    await tester.pump(const Duration(milliseconds: 700));
  });

  testWidgets('bubble moves when selectedIndex changes externally',
      (tester) async {
    await tester.pumpWidget(_app(0, (_) {}));
    final before = tester.getCenter(find.byIcon(Icons.home));
    await tester.pumpWidget(_app(4, (_) {}));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Settings'), findsOneWidget);
    // Home tab itself never moved; only the bubble travelled.
    expect(tester.getCenter(find.byIcon(Icons.home)), before);
  });

  testWidgets('works in dark theme', (tester) async {
    var selected = -1;
    await tester.pumpWidget(_app(1, (i) => selected = i, dark: true));
    await tester.tap(find.text('History'));
    await tester.pump();
    expect(selected, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('centre Add circle is an action, not a selectable tab',
      (tester) async {
    var selected = 0;
    var centreTaps = 0;
    await tester.pumpWidget(StatefulBuilder(builder: (context, setState) {
      return _app(selected, (i) => setState(() => selected = i),
          onCenterTap: () => centreTaps++);
    }));
    expect(find.byIcon(Icons.add), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(centreTaps, 1);
    expect(selected, 0); // selection unchanged
    // Tabs on both sides of the circle still report their own index.
    await tester.tap(find.text('Reports'));
    await tester.pump();
    expect(selected, 2);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.text('History'));
    await tester.pump();
    expect(selected, 1);
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
  });
}
