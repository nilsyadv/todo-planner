import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/domain/account.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../notes/presentation/note_providers.dart';
import '../../settings/presentation/settings_providers.dart';
import '../../tasks/presentation/providers/task_providers.dart';

/// True when the welcome tour should open by itself: a signed-in (not guest)
/// account that has not seen it and has no data yet, so a brand-new sign-up.
///
/// An account that already has tasks or notes is an existing user: the tour
/// is marked as seen for it and never pops up (they can open it from About).
final shouldShowTourProvider = FutureProvider.autoDispose<bool>((ref) async {
  final account = ref.watch(authControllerProvider).value;
  if (account == null || account.provider == AuthProvider.local) return false;
  final settings = ref.watch(appSettingsControllerProvider).value;
  if (settings == null || settings.tourSeen) return false;

  final tasks = await ref.watch(allTasksProvider.future);
  final notes = await ref.watch(notesProvider.future);
  if (tasks.isNotEmpty || notes.isNotEmpty) {
    await ref.read(appSettingsControllerProvider.notifier).setTourSeen(true);
    return false;
  }
  return true;
});
