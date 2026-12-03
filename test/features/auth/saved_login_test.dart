import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/auth/data/saved_login.dart';

import '../../support/fake_auth.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  Future<void> signUp(WidgetTester tester) async {
    await tester.tap(find.text('Sign up').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Sam Lee');
    await tester.enterText(find.byType(TextField).at(1), 'sam@example.com');
    await tester.enterText(find.byType(TextField).at(2), 'long-password');
    await tester.enterText(find.byType(TextField).at(3), 'long-password');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
  }

  testWidgets('after sign-up the app offers to save the login; Save keeps it', (
    tester,
  ) async {
    final app = TestApp(signedIn: false);
    await app.pump(tester);
    await signUp(tester);

    expect(find.text('Log in faster next time?'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(app.savedLogin.login?.email, 'sam@example.com');
    expect(app.savedLogin.login?.password, 'long-password');
    await app.shutDown(tester);
  });

  testWidgets('Not now saves nothing', (tester) async {
    final app = TestApp(signedIn: false);
    await app.pump(tester);
    await signUp(tester);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(app.savedLogin.login, isNull);
    await app.shutDown(tester);
  });

  testWidgets('no offer when the phone has no screen lock', (tester) async {
    final app = TestApp(signedIn: false);
    app.deviceLock.available = false;
    await app.pump(tester);
    await signUp(tester);
    expect(find.text('Log in faster next time?'), findsNothing);
    expect(app.savedLogin.login, isNull);
    await app.shutDown(tester);
  });

  testWidgets('the unlock button logs in after the fingerprint / lock', (
    tester,
  ) async {
    // An account created earlier, with its login saved on the device.
    final first = TestApp(signedIn: false);
    await first.pump(tester);
    await signUp(tester);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final accounts = Map.of(first.emailAccounts.accounts);
    final saved = first.savedLogin.login;
    await first.shutDown(tester);

    // A new start: signed out, but the saved login is still on the device.
    final again = TestApp(signedIn: false);
    again.emailAccounts.accounts.addAll(accounts);
    again.savedLogin.login = saved;
    await again.pump(tester);

    expect(find.text('Unlock with fingerprint or screen lock'), findsOneWidget);
    expect(find.text('Saved login: sam@example.com'), findsOneWidget);

    await tester.tap(find.text('Unlock with fingerprint or screen lock'));
    await tester.pumpAndSettle();
    expect(again.deviceLock.reasons, hasLength(1));
    expect(find.text("What's up, Sam!"), findsOneWidget);
    await again.shutDown(tester);
  });

  testWidgets('a refused or cancelled unlock does not log in', (tester) async {
    final app = TestApp(signedIn: false);
    app.deviceLock.unlocks = false;
    app.savedLogin.login = const SavedLogin(
      email: 'sam@example.com',
      password: 'long-password',
    );
    await app.pump(tester);
    await tester.tap(find.text('Unlock with fingerprint or screen lock'));
    await tester.pumpAndSettle();
    expect(find.text('Unlock was cancelled.'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('Forget removes the saved login and the button', (tester) async {
    final app = TestApp(signedIn: false);
    app.savedLogin.login = const SavedLogin(
      email: 'sam@example.com',
      password: 'long-password',
    );
    await app.pump(tester);
    await tester.tap(find.text('Forget this saved login'));
    await tester.pumpAndSettle();
    expect(app.savedLogin.login, isNull);
    expect(find.text('Unlock with fingerprint or screen lock'), findsNothing);
    await app.shutDown(tester);
  });

  test('the saved password follows a password change', () async {
    final store = MemorySavedLoginStore()
      ..login = const SavedLogin(email: 'a@b.co', password: 'old-password');
    await store.updatePasswordFor('other@b.co', 'x');
    expect(store.login?.password, 'old-password');
    await store.updatePasswordFor('a@b.co', 'new-password');
    expect(store.login?.password, 'new-password');
  });
}
