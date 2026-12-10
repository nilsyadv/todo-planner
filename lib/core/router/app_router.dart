import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../layout/responsive.dart';
import '../theme/wallpaper.dart';
import '../../features/auth/presentation/auth_providers.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/set_password_screen.dart';
import '../../features/auth/presentation/signup_screen.dart';
import '../../features/backup/presentation/backup_screen.dart';
import '../../features/clock/presentation/clock_screen.dart';
import '../../features/about/presentation/about_screen.dart';
import '../../features/focus/presentation/pomodoro_screen.dart';
import '../../features/focus_blocking/presentation/focus_blocking_screen.dart';
import '../../features/habits/presentation/habits_screen.dart';
import '../../features/onboarding/presentation/tour_screen.dart';
import '../../features/review/presentation/review_screen.dart';
import '../../features/trash/presentation/trash_screen.dart';
import '../../features/money/presentation/money_screen.dart';
import '../../features/notes/presentation/note_editor_screen.dart';
import '../../features/notes/presentation/notes_screen.dart';
import '../../features/planner/presentation/planner_screen.dart';
import '../../features/tasks/presentation/screens/ring_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/theme_screen.dart';
import '../../features/library/presentation/library_screen.dart';
import '../../features/tasks/presentation/screens/calendar_screen.dart';
import '../../features/tasks/presentation/screens/create_task_screen.dart';
import '../../features/shell/presentation/home_shell.dart';
import '../../features/support/presentation/contact_screen.dart';
import '../../features/tasks/presentation/screens/mine_screen.dart';
import '../../features/tasks/presentation/screens/task_detail_screen.dart';
import '../../features/tasks/presentation/screens/task_list_screen.dart';

part 'app_router.g.dart';

/// Every page paints the theme wallpaper, so pages are opaque.
///
/// [form] pages (editors, settings) stay a readable width on big screens.
Page<void> _page(GoRouterState state, Widget child, {bool form = false}) =>
    MaterialPage<void>(
      key: state.pageKey,
      child: Wallpaper(
        child: form
            ? Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: Responsive.formWidth,
                  ),
                  child: child,
                ),
              )
            : child,
      ),
    );

@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  // Re-run the redirect whenever the signed-in account changes.
  final refresh = ValueNotifier<int>(0);
  ref.listen(authControllerProvider, (_, _) => refresh.value++);
  ref.listen(pendingSignupProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final path = state.uri.path;
      if (path == '/ring') return null; // an alarm must always show
      final account = auth.value;
      if (account == null) {
        // The sign-up step is only for someone whose first sign-in is waiting.
        if (path == '/signup') {
          return ref.read(pendingSignupProvider) == null ? '/login' : null;
        }
        return path == '/login' ? null : '/login';
      }
      // Logged in with a temporary password: a new one comes first.
      if (account.needsPasswordReset) {
        return path == '/set-password' ? null : '/set-password';
      }
      return (path == '/login' || path == '/signup' || path == '/set-password')
          ? '/'
          : null;
    },
    routes: [
      GoRoute(
        path: '/set-password',
        pageBuilder: (context, state) =>
            _page(state, const SetPasswordScreen()),
      ),
      GoRoute(
        path: '/signup',
        pageBuilder: (context, state) => _page(state, const SignupScreen()),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => _page(state, const LoginScreen()),
      ),
      // The main tabs share a bottom bar and keep their own state.
      StatefulShellRoute.indexedStack(
        pageBuilder: (context, state, shell) =>
            _page(state, HomeShell(shell: shell)),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                pageBuilder: (context, state) =>
                    _page(state, const TaskListScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/calendar',
                pageBuilder: (context, state) =>
                    _page(state, const CalendarScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/mine',
                pageBuilder: (context, state) =>
                    _page(state, const MineScreen()),
              ),
            ],
          ),
        ],
      ),
      // Full-screen routes sit above the tabs, without the bottom bar.
      // 'new' is declared before ':id' so it is not read as an id.
      GoRoute(
        path: '/tasks/new',
        pageBuilder: (context, state) => _page(
          state,
          CreateTaskScreen(
            initialDate: DateTime.tryParse(
              state.uri.queryParameters['date'] ?? '',
            ),
          ),
          form: true,
        ),
      ),
      GoRoute(
        path: '/tasks/:id',
        pageBuilder: (context, state) =>
            _page(state, TaskDetailScreen(taskId: state.pathParameters['id']!)),
      ),
      // 'new' before ':id' so it is not read as an id.
      GoRoute(
        path: '/notes',
        pageBuilder: (context, state) => _page(state, const NotesScreen()),
        routes: [
          GoRoute(
            path: 'new',
            pageBuilder: (context, state) =>
                _page(state, const NoteEditorScreen(), form: true),
          ),
          GoRoute(
            path: ':id',
            pageBuilder: (context, state) => _page(
              state,
              NoteEditorScreen(noteId: state.pathParameters['id']),
              form: true,
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/focus-blocking',
        pageBuilder: (context, state) =>
            _page(state, const FocusBlockingScreen(), form: true),
      ),
      GoRoute(
        path: '/pomodoro',
        pageBuilder: (context, state) => _page(
          state,
          PomodoroScreen(taskId: state.uri.queryParameters['task']),
          form: true,
        ),
      ),
      GoRoute(
        path: '/trash',
        pageBuilder: (context, state) =>
            _page(state, const TrashScreen(), form: true),
      ),
      GoRoute(
        path: '/about',
        pageBuilder: (context, state) =>
            _page(state, const AboutScreen(), form: true),
      ),
      GoRoute(
        path: '/welcome',
        pageBuilder: (context, state) => _page(state, const TourScreen()),
      ),
      GoRoute(
        path: '/review',
        pageBuilder: (context, state) =>
            _page(state, const ReviewScreen(), form: true),
      ),
      GoRoute(
        path: '/money',
        pageBuilder: (context, state) =>
            _page(state, const MoneyScreen(), form: true),
      ),
      GoRoute(
        path: '/habits',
        pageBuilder: (context, state) => _page(state, const HabitsScreen()),
      ),
      // Focus mode: full screen, no chrome.
      GoRoute(
        path: '/focus',
        pageBuilder: (context, state) => _page(state, const ClockScreen()),
      ),
      GoRoute(
        path: '/theme',
        pageBuilder: (context, state) =>
            _page(state, const ThemeScreen(), form: true),
      ),
      GoRoute(
        path: '/contact',
        pageBuilder: (context, state) =>
            _page(state, const ContactScreen(), form: true),
      ),
      GoRoute(
        path: '/settings',
        pageBuilder: (context, state) =>
            _page(state, const SettingsScreen(), form: true),
      ),
      GoRoute(
        path: '/ring',
        pageBuilder: (context, state) => _page(state, const RingScreen()),
      ),
      GoRoute(
        path: '/planner',
        pageBuilder: (context, state) =>
            _page(state, const PlannerScreen(), form: true),
      ),
      GoRoute(
        path: '/backup',
        pageBuilder: (context, state) =>
            _page(state, const BackupScreen(), form: true),
      ),
      GoRoute(
        path: '/library',
        pageBuilder: (context, state) => _page(
          state,
          LibraryScreen(
            initialTab: state.uri.queryParameters['tab'] == 'templates' ? 1 : 0,
          ),
          form: true,
        ),
      ),
      // Old addresses (widget, links) still work.
      GoRoute(path: '/categories', redirect: (_, _) => '/library'),
      GoRoute(path: '/templates', redirect: (_, _) => '/library?tab=templates'),
    ],
  );
}
