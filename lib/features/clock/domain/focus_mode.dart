import 'package:material_ui/material_ui.dart';

/// What the person is doing while the focus clock is on.
enum FocusMode {
  clock('Clock', Icons.access_time, null, Color(0xFF9FA8DA)),
  study(
    'Study',
    Icons.menu_book_outlined,
    'audio/focus_study.wav',
    Color(0xFF81C784),
  ),
  gym('Gym', Icons.fitness_center, 'audio/focus_gym.wav', Color(0xFFFF8A65)),
  meditation(
    'Meditation',
    Icons.self_improvement,
    'audio/focus_meditation.wav',
    Color(0xFFBA68C8),
  );

  const FocusMode(this.label, this.icon, this.asset, this.color);

  final String label;
  final IconData icon;

  /// Looping track (relative to `assets/`); null = silent clock.
  final String? asset;
  final Color color;

  String get trackName => switch (this) {
    clock => '',
    study => 'Deep work',
    gym => 'Workout beat',
    meditation => 'Singing bowls',
  };
}
