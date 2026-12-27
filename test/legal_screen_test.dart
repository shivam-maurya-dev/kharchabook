import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/presentation/screens/legal_screen.dart';

/// Legal bodies are SelectableText, which find.textContaining does not
/// match, so search both Text and SelectableText data.
Finder bodyContaining(String text) => find.byWidgetPredicate((w) =>
    (w is SelectableText && (w.data ?? '').contains(text)) ||
    (w is Text && (w.data ?? '').contains(text)));

/// The doc ListView's own Scrollable (SelectableText bodies create
/// extra Scrollables, so the default finder is ambiguous).
Finder docScrollable() => find
    .descendant(
        of: find.byType(ListView), matching: find.byType(Scrollable))
    .first;

void main() {
  testWidgets('privacy policy shows full text sections', (tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: PrivacyPolicyScreen()));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Privacy Policy'), findsWidgets);
    expect(bodyContaining('No account. No server. No ads.'),
        findsOneWidget);
    // Scroll to the voice section.
    await tester.scrollUntilVisible(find.text('4. Voice entry and the microphone'), 300, scrollable: docScrollable());
    expect(bodyContaining('may be sent to Google'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('15. Changes to this policy'), 300, scrollable: docScrollable());
    expect(find.text('16. Contact'), findsNothing);
    expect(bodyContaining('Shivam'), findsNothing);
  });

  testWidgets('terms show licence and no-advice sections', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TermsScreen()));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Terms and Conditions'), findsWidgets);
    await tester.scrollUntilVisible(find.text('2. No financial, tax, or legal advice'), 300, scrollable: docScrollable());
    expect(bodyContaining('Nothing in the app is financial, tax'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('4. Licence to use the app'), 300, scrollable: docScrollable());
    expect(bodyContaining('All Rights Reserved'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('3. Your data, your responsibility'), -300, scrollable: docScrollable());
    expect(bodyContaining('Backups are your responsibility'),
        findsOneWidget);
    expect(find.text('13. Contact'), findsNothing);
    expect(bodyContaining('Shivam'), findsNothing);
  });
}
