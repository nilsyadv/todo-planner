import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/auth/domain/account.dart';

import '../../support/fake_auth.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  testWidgets('login is the icon and one Google button', (tester) async {
    final app = TestApp(signedIn: false);
    await app.pump(tester, size: const Size(420, 1100));
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.textContaining('Outlook'), findsNothing);
    expect(find.textContaining('Apple'), findsNothing);
    expect(find.textContaining('Yahoo'), findsNothing);
    expect(find.byType(TextField), findsNothing, reason: 'no manual form');
    expect(find.textContaining('Welcome back'), findsNothing);
    expect(find.text('Alarms that really ring'), findsOneWidget);
    expect(find.text('Plan your day. Keep your focus.'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('wide screens put the features beside the sign-in', (
    tester,
  ) async {
    final app = TestApp(signedIn: false);
    await app.pump(tester, size: const Size(1300, 900));
    expect(find.text('Alarms that really ring'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('a person who signed in before gets a quick unlock', (
    tester,
  ) async {
    final app = TestApp(signedIn: false);
    app.accounts.last = testAccount;
    await app.pump(tester, size: const Size(420, 1100));
    expect(find.text('Welcome back, Olivia'), findsOneWidget);
    expect(find.text('olivia@example.com'), findsOneWidget);
    await tester.tap(find.text('Unlock with fingerprint or face'));
    await tester.pumpAndSettle();
    expect(app.deviceLock.reasons, hasLength(1));
    expect(find.text("What's up, Olivia!"), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('a refused unlock stays on login; Not you clears it', (
    tester,
  ) async {
    final app = TestApp(signedIn: false);
    app.accounts.last = testAccount;
    app.deviceLock.unlocks = false;
    await app.pump(tester, size: const Size(420, 1100));
    await tester.tap(find.text('Unlock with fingerprint or face'));
    await tester.pumpAndSettle();
    expect(find.text('Unlock was cancelled.'), findsOneWidget);
    expect(app.accounts.account, isNull);

    await tester.tap(find.text('Not you? Use another account'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Welcome back'), findsNothing);
    expect(app.accounts.last, isNull);
    await app.shutDown(tester);
  });

  testWidgets('no quick unlock when the phone has no lock', (tester) async {
    final app = TestApp(signedIn: false);
    app.accounts.last = testAccount;
    app.deviceLock.available = false;
    await app.pump(tester, size: const Size(420, 1100));
    expect(find.textContaining('Welcome back'), findsNothing);
    await app.shutDown(tester);
  });

  testWidgets('the login page fits a tiny screen at 200% font', (tester) async {
    final app = TestApp(signedIn: false);
    app.accounts.last = testAccount;
    await app.pump(tester, size: const Size(320, 568), textScale: 2.0);
    expect(tester.takeException(), isNull);
    await app.shutDown(tester);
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
