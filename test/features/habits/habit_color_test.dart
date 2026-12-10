import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/habits/domain/habit_color.dart';

void main() {
  test('names are matched to a colour, case-insensitively', () {
    expect(suggestHabitColor('Drink Water')!.value, 0xFF64B5F6);
    expect(suggestHabitColor('Morning run')!.value, 0xFFFF8A65);
    expect(suggestHabitColor('Read 10 pages')!.value, 0xFF7986CB);
    expect(suggestHabitColor('Meditate')!.value, 0xFFBA68C8);
  });

  test('nothing recognised or empty: no suggestion', () {
    expect(suggestHabitColor('Xyzzy'), isNull);
    expect(suggestHabitColor('   '), isNull);
  });

  test('unused colours skip the ones habits already use', () {
    final free = unusedHabitColors([
      habitPalette[0].value,
      habitPalette[2].value,
    ]);
    expect(free.length, habitPalette.length - 2);
    expect(free, isNot(contains(habitPalette[0].value)));
    expect(unusedHabitColors(const []).length, habitPalette.length);
  });

  test('every starter idea has a colour from the palette', () {
    final all = habitPalette.map((s) => s.value).toSet();
    for (final i in habitIdeas) {
      expect(all, contains(i.$2), reason: i.$1);
    }
  });
}
