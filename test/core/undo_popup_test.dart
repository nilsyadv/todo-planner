import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/core/widgets/undo_popup.dart';

void main() {
  var taps = 0;

  Future<void> open(
    WidgetTester tester,
    void Function(BuildContext) show,
  ) async {
    taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () {
                  taps++;
                  show(context);
                },
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
  }

  void deleted(BuildContext c, VoidCallback undo) =>
      showUndoPopup(c, message: 'Note deleted', onUndo: undo);

  testWidgets('stays 6 seconds at the bottom, the page stays usable', (
    tester,
  ) async {
    await open(tester, (c) => deleted(c, () {}));
    expect(find.text('Note deleted'), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(tester.getCenter(find.text('Note deleted')).dy, greaterThan(500));

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(taps, 2, reason: 'the page can be used');
    expect(find.text('Note deleted'), findsOneWidget, reason: 'one at a time');

    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Note deleted'), findsOneWidget, reason: 'still there');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Note deleted'), findsNothing, reason: 'closed itself');
  });

  testWidgets('Undo runs the action once and closes it', (tester) async {
    var undone = 0;
    await open(tester, (c) => deleted(c, () => undone++));
    await tester.tap(find.text('Undo'));
    await tester.tap(find.text('Undo'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(undone, 1);
    expect(find.text('Note deleted'), findsNothing);
    await tester.pump(const Duration(seconds: 8));
    expect(undone, 1);
  });

  testWidgets('a swipe down takes it away without undoing', (tester) async {
    var undone = 0;
    await open(tester, (c) => deleted(c, () => undone++));
    await tester.fling(find.text('Note deleted'), const Offset(0, 200), 1500);
    await tester.pumpAndSettle();
    expect(find.text('Note deleted'), findsNothing);
    expect(undone, 0);
  });

  testWidgets('it stays when the page changes, and can be hidden', (
    tester,
  ) async {
    await open(tester, (c) {
      deleted(c, () {});
      Navigator.of(
        c,
      ).push(MaterialPageRoute<void>(builder: (_) => const Text('next page')));
    });
    expect(find.text('next page'), findsOneWidget);
    expect(find.text('Note deleted'), findsOneWidget);
    hideUndoPopup();
    await tester.pumpAndSettle();
    expect(find.text('Note deleted'), findsNothing);
  });

  testWidgets('a notice has no button and goes after 3 seconds', (
    tester,
  ) async {
    await open(tester, (c) => showNoticePopup(c, 'Summary copied'));
    expect(find.text('Summary copied'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Summary copied'), findsNothing);
  });

  testWidgets('a tap closes a notice', (tester) async {
    await open(tester, (c) => showNoticePopup(c, 'Summary copied'));
    await tester.tap(find.text('Summary copied'));
    await tester.pumpAndSettle();
    expect(find.text('Summary copied'), findsNothing);
  });
}
