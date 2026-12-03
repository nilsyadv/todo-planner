import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/core/widgets/undo_popup.dart';

void main() {
  Future<void> open(WidgetTester tester, VoidCallback onUndo) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showUndoPopup(
                  context,
                  message: 'Note deleted',
                  onUndo: onUndo,
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('a popup that closes by itself after 2 seconds', (tester) async {
    await open(tester, () {});
    expect(find.text('Note deleted'), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Note deleted'), findsOneWidget, reason: 'still open');

    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Note deleted'), findsNothing, reason: 'closed itself');
  });

  testWidgets('Undo runs the action and closes it at once', (tester) async {
    var undone = 0;
    await open(tester, () => undone++);
    await tester.tap(find.text('Undo'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(undone, 1);
    expect(find.text('Note deleted'), findsNothing);
    // Nothing fires later.
    await tester.pump(const Duration(seconds: 6));
    expect(undone, 1);
  });

  testWidgets('Done closes it at once without undoing', (tester) async {
    var undone = 0;
    await open(tester, () => undone++);
    await tester.tap(find.text('Done'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(undone, 0);
    expect(find.text('Note deleted'), findsNothing);
  });
}
