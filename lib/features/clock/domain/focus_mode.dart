import 'package:material_ui/material_ui.dart';

/// What the person is doing while the focus clock is on.
enum FocusMode {
  clock('Clock', Icons.access_time, null),
  study('Study', Icons.menu_book_outlined, 'audio/focus_study.wav'),
  gym('Gym', Icons.fitness_center, 'audio/focus_gym.wav'),
  meditation('Calm', Icons.self_improvement, 'audio/focus_meditation.wav');

  const FocusMode(this.label, this.icon, this.asset);

  final String label;
  final IconData icon;

  /// Looping track (relative to `assets/`); null = silent clock.
  final String? asset;

  String get trackName => switch (this) {
    clock => '',
    study => 'Deep work',
    gym => 'Workout beat',
    meditation => 'Singing bowls',
  };
}
