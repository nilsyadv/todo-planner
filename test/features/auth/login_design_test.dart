import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/auth/domain/account.dart';

import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  testWidgets('login offers email, Google and guest: nothing to set up', (
    tester,
  ) async {
    final app = TestApp(signedIn: false);
    await app.pump(tester, size: const Size(420, 1100));
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Log in'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue as guest'), findsOneWidget);
    // Removed on purpose.
    expect(find.textContaining('Set up'), findsNothing);
    expect(find.textContaining('SSO'), findsNothing);
    expect(find.textContaining('Microsoft'), findsNothing);
    await app.shutDown(tester);
  });

  testWidgets('the switch changes the whole form and the Google label', (
    tester,
  ) async {
    final app = TestApp(signedIn: false);
    await app.pump(tester, size: const Size(420, 1100));
    await tester.tap(find.text('Sign up'));
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);
    expect(find.text('Sign up with Google'), findsOneWidget);
    expect(find.text('Confirm password'), findsOneWidget);

    await tester.tap(find.text('Log in').first);
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Confirm password'), findsNothing);
    await app.shutDown(tester);
  });

  testWidgets('wide screens add the brand panel; phones do not', (
    tester,
  ) async {
    final wide = TestApp(signedIn: false);
    await wide.pump(tester, size: const Size(1300, 900));
    expect(find.text('Alarms that really ring'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    await wide.shutDown(tester);

    final phone = TestApp(signedIn: false);
    await phone.pump(tester, size: const Size(420, 1100));
    expect(find.text('Alarms that really ring'), findsNothing);
    expect(find.text('Plan your day. Keep your focus.'), findsOneWidget);
    await phone.shutDown(tester);
  });

  testWidgets('a Google error is shown on the page', (tester) async {
    final app = TestApp(signedIn: false);
    app.auth.error = const AuthException(
      'Google sign-in is not available in this build yet.',
    );
    await app.pump(tester, size: const Size(420, 1100));
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(find.textContaining('not available in this build'), findsOneWidget);
    await app.shutDown(tester);
  });
}
