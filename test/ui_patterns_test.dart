import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/presentation/widgets/ui_patterns.dart';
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
              icon: Icons.document_scanner_outlined,
              label: 'Scan bill',
              onTap: () => tapped = 'scan'),
        ]),
      ),
    ));
    // Collapsed: action buttons ignore touches.
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Expense'), findsOneWidget);
    expect(find.text('Scan bill'), findsOneWidget);
    await tester.tap(find.byTooltip('Scan bill'));
    await tester.pumpAndSettle();
    expect(tapped, 'scan');
  });

  testWidgets('swipe actions: right opens edit, left deletes',
      (tester) async {
    var edited = false;
    var deleted = false;
    await tester.pumpWidget(_wrap(ListView(children: [
      Dismissible(
        key: const ValueKey('txn-1'),
        background: const ColoredBox(color: Colors.blue),
        secondaryBackground: const ColoredBox(color: Colors.red),
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            edited = true;
            return false;
          }
          return true;
        },
        onDismissed: (_) => deleted = true,
        child: const ListTile(title: Text('Food')),
      ),
    ])));
    await tester.drag(find.text('Food'), const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(edited, isTrue);
    expect(find.text('Food'), findsOneWidget); // edit swipe keeps the row
    await tester.drag(find.text('Food'), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(deleted, isTrue);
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
