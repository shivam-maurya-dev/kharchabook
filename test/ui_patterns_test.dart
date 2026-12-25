import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/presentation/widgets/ui_patterns.dart';
import 'package:kharchabook/presentation/widgets/swipe_actions.dart';
import 'package:kharchabook/presentation/widgets/common.dart';
import 'package:kharchabook/domain/goal.dart';
import 'package:kharchabook/presentation/screens/more_screens.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('skeleton placeholders render shimmer blocks', (tester) async {
    await tester.pumpWidget(_wrap(const HomeSkeleton()));
    expect(find.byType(SkeletonBox), findsWidgets);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(_wrap(const HistorySkeleton()));
    expect(find.byType(SkeletonBox), findsWidgets);
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('speed dial expands, actions fire and collapse',
      (tester) async {
    var tapped = '';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        floatingActionButton: SpeedDialFab(label: 'Add', actions: [
          SpeedDialAction(
              icon: Icons.arrow_upward,
              label: 'Expense',
              onTap: () => tapped = 'expense'),
          SpeedDialAction(
              icon: Icons.arrow_downward,
              label: 'Income',
              onTap: () => tapped = 'income'),
          SpeedDialAction(
              icon: Icons.swap_horiz,
              label: 'Transfer',
              onTap: () => tapped = 'transfer'),
        ]),
      ),
    ));
    // Collapsed: action buttons ignore touches.
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Expense'), findsOneWidget);
    expect(find.text('Income'), findsOneWidget);
    expect(find.text('Transfer'), findsOneWidget);
    expect(find.text('Scan bill'), findsNothing);
    await tester.tap(find.byTooltip('Income'));
    await tester.pumpAndSettle();
    expect(tapped, 'income');
  });

  testWidgets('partial swipe reveals View/Edit/Delete, swipe back closes',
      (tester) async {
    var action = '';
    await tester.pumpWidget(_wrap(ListView(children: [
      SwipeActionRow(
        actions: [
          SwipeAction(
              icon: Icons.visibility_outlined,
              label: 'View',
              background: Colors.blue.shade100,
              foreground: Colors.blue,
              onTap: () => action = 'view'),
          SwipeAction(
              icon: Icons.edit_outlined,
              label: 'Edit',
              background: Colors.green.shade100,
              foreground: Colors.green,
              onTap: () => action = 'edit'),
          SwipeAction(
              icon: Icons.delete_outline,
              label: 'Delete',
              background: Colors.red.shade100,
              foreground: Colors.red,
              onTap: () => action = 'delete'),
        ],
        child: const ListTile(title: Text('Food')),
      ),
    ])));
    // Partial left swipe: card stays, 3 actions revealed.
    await tester.drag(find.text('Food'), const Offset(-260, 0));
    await tester.pumpAndSettle();
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('View'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    // Swipe right: back to normal.
    await tester.drag(find.text('Food'), const Offset(260, 0));
    await tester.pumpAndSettle();
    expect(find.text('Food'), findsOneWidget);
    // Open again and tap View.
    await tester.drag(find.text('Food'), const Offset(-260, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();
    expect(action, 'view');
  });

  testWidgets('3D delete confirmation dialog', (tester) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => FilledButton(
            onPressed: () async => result = await confirmDialog(
                context, 'Delete transaction?', 'Sure?'),
            child: const Text('Ask'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();
    expect(find.text('Delete transaction?'), findsOneWidget);
    expect(find.byIcon(Icons.delete_forever_outlined), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  test('date range presets filter correctly', () {
    final now = DateTime(2026, 12, 25);
    expect(DateRangeSelection.all.contains(DateTime(2020), now), isTrue);
    expect(
        const DateRangeSelection(DatePreset.today)
            .contains(DateTime(2026, 12, 25), now),
        isTrue);
    expect(
        const DateRangeSelection(DatePreset.today)
            .contains(DateTime(2026, 12, 24), now),
        isFalse);
    expect(DateRangeSelection.month.contains(DateTime(2026, 12, 1), now),
        isTrue);
    expect(DateRangeSelection.month.contains(DateTime(2026, 11, 30), now),
        isFalse);
    expect(
        const DateRangeSelection(DatePreset.last30)
            .contains(DateTime(2026, 11, 26), now),
        isTrue);
  });

  testWidgets('goal stepper validates and creates goal', (tester) async {
    SavingsGoal? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => FilledButton(
            onPressed: () async {
              result = await showDialog<SavingsGoal>(
                  context: context,
                  builder: (_) => const GoalStepperDialog());
            },
            child: const Text('New'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    expect(find.byType(Stepper), findsOneWidget);
    // Empty name: Continue must not advance.
    await tester.tap(find.text('Continue').hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.text('Goal name is required'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Bike');
    await tester.tap(find.text('Continue').hitTestable().first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, '50000');
    await tester.tap(find.text('Continue').hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.text('Create goal').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Create goal').hitTestable().first);
    await tester.pumpAndSettle();
    expect(result?.name, 'Bike');
    expect(result?.target, 50000);
  });
}
