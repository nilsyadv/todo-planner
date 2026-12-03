import '../../categories/domain/category.dart';

/// Words that hint at a kind of category. Kept short and plain: this is a
/// guess shown as a suggestion, never applied silently.
const _hints = <String, List<String>>{
  'work': [
    'meeting',
    'email',
    'report',
    'client',
    'invoice',
    'deadline',
    'project',
    'presentation',
    'office',
    'boss',
    'team',
    'call with',
    'proposal',
    'standup',
    'review',
    'sprint',
  ],
  'study': [
    'exam',
    'homework',
    'study',
    'lecture',
    'assignment',
    'revise',
    'revision',
    'read chapter',
    'class',
    'course',
    'quiz',
    'thesis',
    'notes',
    'practice',
    'learn',
  ],
  'personal': [
    'buy',
    'groceries',
    'gym',
    'doctor',
    'dentist',
    'family',
    'mom',
    'dad',
    'birthday',
    'clean',
    'laundry',
    'cook',
    'walk',
    'pay rent',
    'bills',
    'friend',
    'workout',
    'dinner',
    'shopping',
    'appointment',
  ],
};

/// The category [title] most likely belongs to, or null when nothing fits.
///
/// 1. A category whose own name appears in the title wins.
/// 2. Otherwise the hint words of the categories named work / study /
///    personal (or containing that word) are counted.
Category? suggestCategory(String title, List<Category> categories) {
  final text = ' ${title.toLowerCase().trim()} ';
  if (text.trim().length < 3 || categories.isEmpty) return null;

  for (final c in categories) {
    final name = c.name.toLowerCase().trim();
    if (name.length >= 3 && text.contains(name)) return c;
  }

  Category? best;
  var bestScore = 0;
  for (final c in categories) {
    final name = c.name.toLowerCase();
    for (final e in _hints.entries) {
      if (!name.contains(e.key)) continue;
      final score = e.value.where((w) => text.contains(w)).length;
      if (score > bestScore) {
        bestScore = score;
        best = c;
      }
    }
  }
  return best;
}
