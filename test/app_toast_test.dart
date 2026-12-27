import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/presentation/state/app_state.dart';
import 'package:kharchabook/presentation/widgets/app_toast.dart';
import 'package:kharchabook/presentation/widgets/voice_entry_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget host({bool disableAnimations = false, EdgeInsets padding = EdgeInsets.zero}) =>
    MaterialApp(
      builder: (context, inner) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: disableAnimations,
          padding: padding,
          viewPadding: padding,
        ),
        child: inner!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => AppToast.success(context, 'Entry added'),
              child: const Text('show'),
            ),
          ),
        ),
      ),
    );

Future<void> showToast(
  WidgetTester tester,
  void Function(BuildContext) show,
) async {
  final context = tester.element(find.text('show'));
  show(context);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  tearDown(AppToast.dismissAll);

  testWidgets('success toast slides in top-right with icon and progress',
      (tester) async {
    await tester.pumpWidget(host());
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Entry added'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    expect(find.byKey(const ValueKey('toast-progress')), findsOneWidget);
    final rect = tester.getRect(find.text('Entry added'));
    expect(rect.top, lessThan(120), reason: 'toast is at the top');
    expect(rect.right, greaterThan(400), reason: 'toast is on the right');

    // Auto-dismiss after a few seconds.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Entry added'), findsNothing);
  });

  testWidgets('error, warning and info have their own icons', (tester) async {
    await tester.pumpWidget(host());
    await showToast(tester, (c) => AppToast.error(c, 'Could not save'));
    await showToast(tester, (c) => AppToast.warning(c, 'Enter amount'));
    await showToast(tester, (c) => AppToast.info(c, 'Shared text'));
    expect(find.byIcon(Icons.error_rounded), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    expect(find.byIcon(Icons.info_rounded), findsOneWidget);
    AppToast.dismissAll();
    await tester.pump();
  });

  testWidgets('Undo action runs and dismisses the toast', (tester) async {
    await tester.pumpWidget(host());
    var undone = false;
    await showToast(
      tester,
      (c) => AppToast.success(c, 'Wallet deleted',
          actionLabel: 'Undo', onAction: () => undone = true),
    );
    await tester.tap(find.text('Undo'));
    await tester.pump(); // start exit ticker
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(undone, isTrue);
    expect(find.text('Wallet deleted'), findsNothing);
  });

  testWidgets('queue: at most three visible, fourth waits its turn',
      (tester) async {
    await tester.pumpWidget(host());
    for (var i = 1; i <= 4; i++) {
      await showToast(
          tester,
          (c) => AppToast.info(c, 'Toast $i',
              duration: const Duration(seconds: 30)));
    }
    expect(find.text('Toast 1'), findsOneWidget);
    expect(find.text('Toast 3'), findsOneWidget);
    expect(find.text('Toast 4'), findsNothing);

    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pump(); // start exit ticker
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Toast 4'), findsOneWidget);
    AppToast.dismissAll();
    await tester.pump();
  });

  testWidgets('swipe right dismisses', (tester) async {
    await tester.pumpWidget(host());
    await showToast(tester,
        (c) => AppToast.info(c, 'Swipe me', duration: const Duration(seconds: 30)));
    await tester.drag(find.text('Swipe me'), const Offset(300, 0));
    await tester.pump(); // start exit ticker
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('Swipe me'), findsNothing);
  });

  testWidgets('disableAnimations: toast appears and auto-dismisses',
      (tester) async {
    await tester.pumpWidget(host(disableAnimations: true));
    final context = tester.element(find.text('show'));
    AppToast.warning(context, 'Validation message');
    await tester.pump();
    expect(find.text('Validation message'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text('Validation message'), findsNothing);
  });

  testWidgets('voice sheet Preview button fully above bottom nav inset',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      builder: (context, inner) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: const EdgeInsets.only(bottom: 48),
          viewPadding: const EdgeInsets.only(bottom: 48),
        ),
        child: inner!,
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: VoiceEntrySheet(state: AppState()),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    final preview = find.text('Preview dekho');
    expect(preview, findsOneWidget);
    final rect = tester.getRect(preview);
    expect(rect.bottom, lessThanOrEqualTo(800 - 48),
        reason: 'Preview button must not hide behind the nav bar');
    expect(rect.top, greaterThan(0));
  });
}
