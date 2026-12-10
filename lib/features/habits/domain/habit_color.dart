/// Colours for habits and a suggestion from the habit's name. Plain Dart.
library;

class HabitSwatch {
  const HabitSwatch(this.value, this.name);

  final int value;
  final String name;
}

/// Twelve soft, readable colours (none is a harsh neon, all work on light and
/// dark pages).
const habitPalette = <HabitSwatch>[
  HabitSwatch(0xFF4DB6AC, 'Teal'),
  HabitSwatch(0xFF64B5F6, 'Sky'),
  HabitSwatch(0xFF7986CB, 'Indigo'),
  HabitSwatch(0xFFBA68C8, 'Orchid'),
  HabitSwatch(0xFFF06292, 'Rose'),
  HabitSwatch(0xFFFF8A65, 'Coral'),
  HabitSwatch(0xFFFFB74D, 'Amber'),
  HabitSwatch(0xFFDCC85A, 'Sun'),
  HabitSwatch(0xFF81C784, 'Leaf'),
  HabitSwatch(0xFF9CCC65, 'Lime'),
  HabitSwatch(0xFFA1887F, 'Clay'),
  HabitSwatch(0xFF90A4AE, 'Slate'),
];

const _rules = <(List<String>, int, String)>[
  (['water', 'drink', 'hydrat', 'tea'], 0xFF64B5F6, 'Water is blue'),
  (
    ['read', 'book', 'study', 'learn', 'course', 'write', 'journal'],
    0xFF7986CB,
    'Calm focus',
  ),
  (
    [
      'run',
      'jog',
      'gym',
      'workout',
      'exercise',
      'lift',
      'sport',
      'cycle',
      'swim',
    ],
    0xFFFF8A65,
    'Energy',
  ),
  (
    [
      'walk',
      'steps',
      'hike',
      'outdoor',
      'garden',
      'fruit',
      'veg',
      'salad',
      'eat',
      'cook',
    ],
    0xFF81C784,
    'Fresh and healthy',
  ),
  (
    ['meditat', 'yoga', 'breath', 'mindful', 'stretch', 'pray', 'gratitude'],
    0xFFBA68C8,
    'Quiet and calm',
  ),
  (['sleep', 'bed', 'wake', 'rest', 'nap'], 0xFF4DB6AC, 'Rest'),
  (['save', 'budget', 'money', 'invest', 'spend'], 0xFFDCC85A, 'Money'),
  (
    ['call', 'family', 'friend', 'love', 'date', 'kiss', 'thank'],
    0xFFF06292,
    'People',
  ),
  (['clean', 'tidy', 'laundry', 'dish', 'make bed'], 0xFF90A4AE, 'Home chores'),
  (
    ['vitamin', 'medic', 'pill', 'floss', 'brush', 'skin'],
    0xFFFFB74D,
    'Daily care',
  ),
];

class ColorSuggestion {
  const ColorSuggestion(this.value, this.reason);

  final int value;
  final String reason;
}

/// A colour that fits [name] ("Drink water" -> blue). Null when no word of the
/// name is recognised.
ColorSuggestion? suggestHabitColor(String name) {
  final text = name.toLowerCase();
  if (text.trim().isEmpty) return null;
  for (final r in _rules) {
    for (final w in r.$1) {
      if (text.contains(w)) return ColorSuggestion(r.$2, r.$3);
    }
  }
  return null;
}

/// Palette colours no habit uses yet, in palette order: a new habit is easier
/// to tell apart when it has its own colour.
List<int> unusedHabitColors(Iterable<int> used) {
  final taken = used.toSet();
  return [
    for (final s in habitPalette)
      if (!taken.contains(s.value)) s.value,
  ];
}

/// Starter habits for the empty page, each with a fitting colour.
const habitIdeas = <(String, int)>[
  ('Drink water', 0xFF64B5F6),
  ('Read 10 pages', 0xFF7986CB),
  ('Walk 20 minutes', 0xFF81C784),
  ('Meditate', 0xFFBA68C8),
  ('Sleep before 11', 0xFF4DB6AC),
  ('Stretch', 0xFFFFB74D),
];
