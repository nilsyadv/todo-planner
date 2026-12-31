import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/home/presentation/home_screen.dart';

/// A task title in the list of the Today page (not in its other cards, which
/// show the same titles).
Finder inList(String title) =>
    find.descendant(of: find.byType(HomeTaskRow), matching: find.text(title));
