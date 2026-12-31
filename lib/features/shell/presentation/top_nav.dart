import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../focus/presentation/focus_providers.dart';
import 'home_shell.dart' show homeScaffoldKey;

/// The pages inside the shell, in the order of its branches (`app_router`).
enum NavBranch {
  today,
  calendar,
  pomodoro,
  goals,
  progress,
  habits,
  notes,
  money,
  library,
}

/// True when a page has room to show the navigation inside its own header;
/// otherwise the shell shows it on top. Calendar needs more room: it also has
/// its view switch and arrows there.
bool topNavInline(BuildContext context, {bool calendar = false}) =>
    MediaQuery.sizeOf(context).width /
        MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0) >=
    (calendar ? 1300 : 1100);

/// First row of a main page: [left], the navigation when it fits, [right].
class MainPageHeader extends StatelessWidget {
  const MainPageHeader({
    super.key,
    required this.left,
    this.right = const SizedBox.shrink(),
    this.calendar = false,
  });

  final bool calendar;

  final Widget left, right;

  @override
  Widget build(BuildContext context) =>
      topNavInline(context, calendar: calendar)
      ? Row(
          children: [
            Expanded(child: left),
            SizedBox(
              width: 500,
              child: TopNav(shell: StatefulNavigationShell.of(context).widget),
            ),
            Expanded(
              child: Align(alignment: Alignment.centerRight, child: right),
            ),
          ],
        )
      : Row(
          children: [
            Expanded(child: left),
            const SizedBox(width: 8),
            right,
          ],
        );
}

/// Title of a main page with one line under it.
class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: t.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        if (subtitle != null)
          Text(
            subtitle!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.textTheme.bodyLarge?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

/// The main action of a page: a labelled button, only the icon on phones.
class PageAction extends StatelessWidget {
  const PageAction(
    this.label, {
    super.key,
    required this.tooltip,
    required this.onPressed,
  });

  final String label, tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MediaQuery.sizeOf(context).width >= 700
        ? Tooltip(
            message: tooltip,
            child: FilledButton.icon(
              onPressed: onPressed,
              icon: const Icon(Icons.add),
              label: Text(label),
            ),
          )
        : IconButton(
            tooltip: tooltip,
            style: IconButton.styleFrom(
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
            ),
            icon: const Icon(Icons.add),
            onPressed: onPressed,
          );
  }
}

/// Main navigation: Today, Calendar, Focus (the full-screen clock), Pomodoro,
/// and More: the side bar with everything else.
class TopNav extends ConsumerWidget {
  const TopNav({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final scheme = t.colorScheme;

    final current = NavBranch.values[shell.currentIndex];
    const main = [NavBranch.today, NavBranch.calendar, NavBranch.pomodoro];

    void open(NavBranch b) => shell.goBranch(
      b.index,
      // Tapping the open page goes back to its start; the timer keeps its
      // task.
      initialLocation: b == current && b != NavBranch.pomodoro,
    );

    final narrow = MediaQuery.sizeOf(context).width < 600;

    Widget item(String label, VoidCallback onTap, {bool on = false}) {
      return Flexible(
        // On phones a longer word gets more room, so all keep one text size.
        flex: narrow ? label.length + 3 : 1,
        child: Semantics(
          selected: on,
          button: true,
          child: Material(
            color: on ? scheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: t.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: on ? scheme.onPrimary : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: Material(
        color: scheme.brightness == Brightness.dark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.white,
        borderRadius: BorderRadius.circular(26),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              item(
                'Today',
                () => open(NavBranch.today),
                on: current == NavBranch.today,
              ),
              item(
                'Calendar',
                () => open(NavBranch.calendar),
                on: current == NavBranch.calendar,
              ),
              item('Focus', () => context.push('/focus')),
              // A running timer stays in view on every page.
              ValueListenableBuilder(
                valueListenable: ref.watch(pomodoroRunProvider),
                builder: (context, run, _) => item(
                  run == null || current == NavBranch.pomodoro
                      ? 'Pomodoro'
                      : run.left,
                  () {
                    final uri = GoRouterState.of(context).uri;
                    // From the history back to the timer, with its task.
                    current == NavBranch.pomodoro &&
                            uri.path == '/pomodoro/history'
                        ? context.go(uri.replace(path: '/pomodoro').toString())
                        : open(NavBranch.pomodoro);
                  },
                  on: current == NavBranch.pomodoro,
                ),
              ),
              item(
                'More',
                () => homeScaffoldKey.currentState?.openDrawer(),
                on: !main.contains(current),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
