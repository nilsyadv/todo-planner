import 'package:planner/features/home/presentation/home_screen.dart';
import 'package:planner/features/tasks/presentation/screens/calendar_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/features/auth/data/profile_fetch.dart';
import 'package:planner/features/auth/domain/account.dart';
import 'package:planner/features/support/presentation/contact_screen.dart';

import '../../support/fake_auth.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  Future<void> openDrawer(WidgetTester tester) async {
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
  }

  testWidgets('there is no bottom bar; the side bar holds the profile', (
    tester,
  ) async {
    final app = TestApp();
    app.accounts.account = Account(
      provider: AuthProvider.google,
      email: 'olivia@example.com',
      name: 'Olivia Mitchell',
      birthday: DateTime(1995, 3, 12),
      gender: 'Female',
    );
    await app.pump(tester);
    expect(find.byType(NavigationBar), findsNothing);

    await openDrawer(tester);
    expect(find.text('Olivia Mitchell'), findsOneWidget);
    expect(find.text('olivia@example.com'), findsOneWidget);
    expect(find.text('March 12, 1995'), findsOneWidget);
    expect(find.text('Female'), findsOneWidget);
    expect(find.text('Signed in with Google'), findsOneWidget);
    for (final label in [
      'Goals',
      'Progress',
      'Habits',
      'Notes',
      'Money',
      'Categories & templates',
      'Help & contact',
    ]) {
      expect(
        find.descendant(of: find.byType(Drawer), matching: find.text(label)),
        findsOneWidget,
        reason: label,
      );
    }
    for (final gone in ['Tasks', 'Recently deleted', 'Focus clock']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    await app.shutDown(tester);
  });

  testWidgets(
    'missing details invite the person to add them, and can be saved',
    (tester) async {
      final app = TestApp(); // testAccount has no birthday or gender
      await app.pump(tester);
      await openDrawer(tester);
      expect(find.text('Add birthday'), findsOneWidget);
      expect(find.text('Add gender'), findsOneWidget);

      await tester.tap(find.byTooltip('Edit profile'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Male'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Male'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(app.accounts.account?.gender, 'Male');
      expect(find.text('Add gender'), findsNothing);
      await app.shutDown(tester);
    },
  );

  testWidgets('side bar navigates and Help & contact opens', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await openDrawer(tester);
    await tester.tap(
      find.descendant(of: find.byType(Drawer), matching: find.text('Progress')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Progress'), findsOneWidget, reason: 'page title');

    await openDrawer(tester);
    await tester.tap(find.text('Help & contact'));
    await tester.pumpAndSettle();
    expect(find.text(supportEmail), findsOneWidget);
    await app.shutDown(tester);
  });

  testWidgets('Focus opens from the top navigation and leaves again', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(find.text('Focus'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byTooltip('Leave focus mode'), findsOneWidget);
    await tester.tap(find.byTooltip('Leave focus mode'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byTooltip('Leave focus mode'), findsNothing);
    await app.shutDown(tester);
  });

  testWidgets('contact: mail launch, and a copy fallback with no mail app', (
    tester,
  ) async {
    Uri? launched;
    await tester.pumpWidget(
      MaterialApp(
        home: ContactScreen(
          launcher: (u) async {
            launched = u;
            return false; // no mail app
          },
        ),
      ),
    );
    expect(supportEmail, 'nilsh.ydav@gmail.com');
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    await tester.tap(find.text('Send email'));
    // Not pumpAndSettle: the message popup closes itself after 2 s.
    await tester.pump(const Duration(milliseconds: 600));
    expect(launched?.scheme, 'mailto');
    expect(launched?.path, supportEmail);
    expect(copied, [supportEmail]);
    expect(find.textContaining('No mail app'), findsOneWidget);
  });

  group('profile parsing', () {
    test('Google People: account entries win, year-less birthday kept', () {
      final p = parseGooglePerson({
        'names': [
          {'displayName': 'Contact Name'},
          {
            'displayName': 'Real Name',
            'metadata': {
              'source': {'type': 'ACCOUNT'},
            },
          },
        ],
        'photos': [
          {'url': 'https://x/p.jpg'},
        ],
        'birthdays': [
          {
            'date': {'year': 1990, 'month': 7, 'day': 4},
          },
        ],
        'genders': [
          {'value': 'female', 'formattedValue': 'Female'},
        ],
      });
      expect(p.name, 'Real Name');
      expect(p.photoUrl, 'https://x/p.jpg');
      expect(p.birthday, DateTime(1990, 7, 4));
      expect(p.gender, 'Female');
    });

    test('Google People: nothing shared gives nulls', () {
      final p = parseGooglePerson({});
      expect(p.name, isNull);
      expect(p.birthday, isNull);
      expect(p.gender, isNull);
    });

    test('Graph: real birthday kept, placeholder year ignored', () {
      expect(
        parseGraphMe({'displayName': 'Sam', 'birthday': '1988-02-03T00:00:00Z'})
            .birthday,
        DateTime(1988, 2, 3),
      );
      expect(
        parseGraphMe({'birthday': '0001-01-01T00:00:00Z'}).birthday,
        isNull,
      );
    });

    test('Account JSON round trip keeps the profile', () {
      final a = Account(
        provider: AuthProvider.google,
        email: 'a@b.c',
        name: 'A',
        photoUrl: 'https://x/p.jpg',
        birthday: DateTime(2001, 1, 9),
        gender: 'Other',
      );
      final b = Account.fromJson(a.toJson())!;
      expect(b.birthday, DateTime(2001, 1, 9));
      expect(b.gender, 'Other');
      expect(b.photoUrl, 'https://x/p.jpg');
      expect(testAccount.mergedWith(a).birthday, DateTime(2001, 1, 9));
    });
  });

  testWidgets('top navigation: Today, Calendar, Pomodoro, and More opens the '
      'side bar', (tester) async {
    final app = TestApp();
    for (final size in const [Size(400, 900), Size(1400, 876)]) {
      await app.pump(tester, size: size);
      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();
      expect(find.byType(CalendarScreen), findsOneWidget);
      await tester.tap(find.text('Today').first);
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('More'), findsOneWidget, reason: 'one bar at $size');
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      for (final label in ['Goals', 'Progress', 'Notes', 'Money']) {
        expect(
          find.descendant(of: find.byType(Drawer), matching: find.text(label)),
          findsOneWidget,
          reason: label,
        );
      }
      await tester.tapAt(Offset(size.width - 5, size.height - 5));
      await tester.pumpAndSettle();
    }
    await app.shutDown(tester);
  });

  testWidgets('Android back on another main page returns to Today', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    await openDrawer(tester);
    await tester.tap(find.text('Notes'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    await app.shutDown(tester);
  });
}
