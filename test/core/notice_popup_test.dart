import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:planner/core/widgets/undo_popup.dart';

void main() {
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showNoticePopup(context, 'Summary copied'),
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

  testWidgets('a notice is a centred dialog with only Done', (tester) async {
    await open(tester);
    expect(
      find.byType(AlertDialog),
      findsOneWidget,
      reason: 'same look as the confirmation dialog',
    );
    expect(
      find.byType(LinearProgressIndicator),
      findsNothing,
      reason: 'no timeout bar',
    );
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Summary copied'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    final centre = tester.getCenter(find.byType(Dialog));
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect((centre.dx - screen.width / 2).abs(), lessThan(1));
    expect((centre.dy - screen.height / 2).abs(), lessThan(2));
  });

  testWidgets('it closes by itself after 2 seconds', (tester) async {
    await open(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Summary copied'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Summary copied'), findsNothing);
  });

  testWidgets('Done closes it at once', (tester) async {
    await open(tester);
    await tester.tap(find.text('Done'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Summary copied'), findsNothing);
  });
}
