import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/auth/data/auth_gateway.dart';
import 'package:planner/features/auth/domain/account.dart';

import '../../support/drawer_nav.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  testWidgets('first screen is login when nobody is signed in', (tester) async {
    final app = TestApp(signedIn: false);
    await app.pump(tester);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Tasks'), findsNothing, reason: 'no tabs before login');
    await app.shutDown(tester);
  });

  testWidgets('a first sign-in goes through sign-up before the app', (
    tester,
  ) async {
    final app = TestApp(signedIn: false);
    await app.pump(tester);
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);
    expect(find.text('olivia@example.com'), findsOneWidget);
    expect(app.accounts.account, isNull, reason: 'not signed in yet');

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.text("What's up, Olivia!"), findsOneWidget);
    expect(app.accounts.account?.email, 'olivia@example.com');
    await app.shutDown(tester);
  });

  testWidgets('sign-up can be left for another account', (tester) async {
    final app = TestApp(signedIn: false);
    await app.pump(tester);
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use a different account'));
    await tester.pumpAndSettle();
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(app.auth.signedOut, contains(AuthProvider.google));
    await app.shutDown(tester);
  });

  testWidgets('a returning user goes straight in', (tester) async {
    final app = TestApp(signedIn: false);
    await app.pump(tester);
    // First time: sign up, then sign out.
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Menu').first);
    await tester.pumpAndSettle();
    final out = find.descendant(
      of: find.byType(Drawer),
      matching: find.text('Sign out'),
    );
    await tester.ensureVisible(out);
    await tester.pumpAndSettle();
    await tester.tap(out);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Continue with Google'), findsOneWidget);

    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsNothing);
    expect(find.text("What's up, Olivia!"), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('a failed sign-in shows the reason and stays on login', (
    tester,
  ) async {
    final app = TestApp(signedIn: false);
    app.auth.error = const AuthException('Sign-in was cancelled.');
    await app.pump(tester);
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(find.text('Sign-in was cancelled.'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('an old saved guest is cleared: the app starts at login', (
    tester,
  ) async {
    final app = TestApp(signedIn: false);
    app.accounts.account = const Account(
      provider: AuthProvider.local,
      email: '',
      name: 'Guest',
    );
    await app.pump(tester);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(app.accounts.account, isNull);
    await app.shutDown(tester);
  });

  testWidgets('sign out from the side bar returns to login', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(find.byTooltip('Menu').first);
    await tester.pumpAndSettle();
    final item = find.descendant(
      of: find.byType(Drawer),
      matching: find.text('Sign out'),
    );
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.byType(Drawer), findsNothing);
    await app.shutDown(tester);
  });

  testWidgets('a remembered account skips login', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    expect(find.text('Continue with Google'), findsNothing);
    expect(find.text("What's up, Olivia!"), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('sign out from settings returns to login', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await openFromDrawer(tester, 'Settings');
    expect(find.text('Olivia Mitchell'), findsOneWidget);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(app.accounts.account, isNull);
    expect(app.auth.signedOut, [AuthProvider.google]);
    await app.shutDown(tester);
  });

  test('Account.firstName and JSON', () {
    const a = Account(
      provider: AuthProvider.microsoft,
      email: 'sam.lee@outlook.com',
      name: '',
    );
    expect(a.firstName, 'sam.lee');
    expect(Account.fromJson(a.toJson())?.provider, AuthProvider.microsoft);
    expect(Account.fromJson({'provider': 'nope'}), isNull);
  });

  test('decodeJwtClaims reads name and email, survives junk', () {
    // {"name":"Ann","email":"a@b.c"}
    const jwt = 'x.eyJuYW1lIjoiQW5uIiwiZW1haWwiOiJhQGIuYyJ9.y';
    expect(decodeJwtClaims(jwt)['name'], 'Ann');
    expect(decodeJwtClaims('junk'), isEmpty);
    expect(decodeJwtClaims(null), isEmpty);
  });
}
