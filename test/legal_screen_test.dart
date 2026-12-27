import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/presentation/screens/legal_screen.dart';

void main() {
  testWidgets('privacy policy shows full text sections', (tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: PrivacyPolicyScreen()));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Privacy Policy'), findsWidgets);
    expect(find.textContaining('No account. No server. No ads.'),
        findsOneWidget);
    // Scroll to the voice section.
    await tester.scrollUntilVisible(
        find.text('4. Voice entry and the microphone'), 300);
    expect(find.textContaining('may be sent to Google'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('16. Contact'), 300);
    expect(find.textContaining('Shivam Maurya'), findsWidgets);
  });

  testWidgets('terms show licence and no-advice sections', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TermsScreen()));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Terms and Conditions'), findsWidgets);
    await tester.scrollUntilVisible(
        find.text('2. No financial, tax, or legal advice'), 300);
    expect(find.textContaining('not financial, tax'), findsOneWidget);
    await tester.scrollUntilVisible(
        find.text('4. Licence to use the app'), 300);
    expect(find.textContaining('All Rights Reserved'), findsOneWidget);
    await tester.scrollUntilVisible(
        find.text('3. Your data, your responsibility'), -300);
    expect(find.textContaining('Backups are your responsibility'),
        findsOneWidget);
  });
}
