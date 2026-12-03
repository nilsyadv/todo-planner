import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'clock_provider.g.dart';

/// Today's date (local midnight). Invalidated when the app resumes so screens
/// that depend on "today" move on after midnight.
@Riverpod(keepAlive: true)
DateTime today(Ref ref) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}
