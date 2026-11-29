import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/wallpaper.dart';
import '../domain/app_settings.dart';
import '../../../core/tenancy/tenant_providers.dart';
import 'settings_providers.dart';

/// Theme = wallpaper + colors + card style + font + app icon.
class ThemeScreen extends ConsumerWidget {
  const ThemeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(appSettingsControllerProvider).value ?? const AppSettings();
    final controller = ref.read(appSettingsControllerProvider.notifier);
    final current = themeById(settings.themeId);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    Widget section(String title, Widget child, {String? hint}) => Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
              color: scheme.primary,
            ),
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                hint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Theme')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          section(
            'Wallpaper & style',
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (final option in appThemeOptions)
                  _ThemePreviewCard(
                    option: option,
                    selected: option.id == current.id,
                    onTap: () => controller.setTheme(option.id),
                  ),
              ],
            ),
            hint:
                'Each theme changes the wallpaper, colors, cards, font and app '
                'icon together.',
          ),
          section(
            'My wallpaper',
            _MyWallpaper(settings: settings),
            hint: 'Use one of your own photos behind every screen.',
          ),
          section(
            'Light or dark',
            SegmentedButton<AppThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: AppThemeMode.system,
                  label: Text('System'),
                ),
                ButtonSegment(value: AppThemeMode.light, label: Text('Light')),
                ButtonSegment(value: AppThemeMode.dark, label: Text('Dark')),
              ],
              selected: {
                current.forceDark ? AppThemeMode.dark : settings.themeMode,
              },
              onSelectionChanged: current.forceDark
                  ? null
                  : (s) => controller.setThemeMode(s.first),
            ),
            hint: current.forceDark ? '${current.name} is always dark.' : null,
          ),
          section(
            'Font',
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text(
                    current.font == null ? 'Default' : "${current.name}'s font",
                  ),
                  selected: settings.fontId == null,
                  onSelected: (_) => controller.setFont(null),
                ),
                for (final f in appFonts)
                  if (f.id != 'default' || current.font != null)
                    ChoiceChip(
                      label: Text(f.label),
                      selected: settings.fontId == f.id,
                      onSelected: (_) => controller.setFont(f.id),
                    ),
              ],
            ),
            hint: 'Fonts download once, then work offline.',
          ),
          section(
            'App icon',
            _IconPicker(settings: settings),
            hint: 'The icon on your home screen.',
          ),
        ],
      ),
    );
  }
}

/// A small phone-shaped preview drawn with the theme's real wallpaper.
class _ThemePreviewCard extends StatelessWidget {
  const _ThemePreviewCard({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final AppThemeOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = option.forceDark
        ? Brightness.dark
        : Theme.of(context).brightness;
    final data = brightness == Brightness.dark
        ? AppTheme.dark(option)
        : AppTheme.light(option);
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      selected: selected,
      label: '${option.name} theme',
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 150,
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 210,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected ? scheme.primary : Colors.transparent,
                    width: 2.5,
                  ),
                ),
                padding: const EdgeInsets.all(3),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(17),
                  child: Theme(
                    data: data,
                    child: Builder(
                      builder: (context) => Wallpaper(
                        ignorePhoto: true,
                        child: _MiniScreen(selected: selected),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                option.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  color: selected ? scheme.primary : null,
                ),
              ),
              if (option.tagline.isNotEmpty)
                Text(
                  option.tagline,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniScreen extends StatelessWidget {
  const _MiniScreen({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final wall = Theme.of(context).extension<WallpaperTheme>();
    Widget row(double w) => Container(
      margin: const EdgeInsets.only(bottom: 6),
      height: 26,
      decoration: ShapeDecoration(
        color: wall?.card,
        shape: cardShape(context, radius: 9),
      ),
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: scheme.primary, width: 1.5),
            ),
          ),
          const SizedBox(width: 5),
          Container(
            width: w,
            height: 4,
            decoration: BoxDecoration(
              color: scheme.onSurface.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 6),
          Container(
            width: 56,
            height: 7,
            decoration: BoxDecoration(
              color: scheme.onSurface.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(height: 12),
          const Spacer(),
          row(46),
          row(62),
          row(38),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: wall?.accent ?? scheme.primary,
                shape: BoxShape.circle,
              ),
              child: selected
                  ? const Icon(Icons.check, size: 16, color: Colors.white)
                  : const Icon(Icons.add, size: 16, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _MyWallpaper extends ConsumerWidget {
  const _MyWallpaper({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(appSettingsControllerProvider.notifier);
    final media = ref.read(userMediaProvider);
    final has = settings.wallpaperPath != null;
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilledButton.tonalIcon(
          icon: const Icon(Icons.photo_library_outlined),
          label: Text(has ? 'Change photo' : 'Choose a photo'),
          onPressed: () async {
            final path = await media.pickImage(
              'wallpaper-${ref.read(currentTenantProvider)?.key ?? 'x'}',
            );
            if (path != null) await controller.setWallpaper(path);
          },
        ),
        if (has)
          TextButton.icon(
            icon: const Icon(Icons.close),
            label: const Text('Use theme wallpaper'),
            onPressed: () async {
              await media.delete(settings.wallpaperPath);
              await controller.setWallpaper(null);
            },
          ),
      ],
    );
  }
}

class _IconPicker extends ConsumerWidget {
  const _IconPicker({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(appSettingsControllerProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final following = settings.appIconId == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Icon follows the theme'),
          subtitle: const Text(
            'Some phones need the icon added to the home screen again.',
          ),
          value: following && settings.themeAppIcon,
          onChanged: (on) async {
            await controller.setThemeAppIcon(on);
            if (on) await controller.setAppIcon(null);
          },
        ),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            // Only themes with a launcher icon of their own.
            for (final t in appThemeOptions)
              if (t.iconId == null)
                Semantics(
                  button: true,
                  label: '${t.name} app icon',
                  selected: settings.launcherIconId == t.id,
                  child: GestureDetector(
                    onTap: () => controller.setAppIcon(t.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: settings.launcherIconId == t.id
                              ? scheme.primary
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          'assets/icon/themes/${t.id}.png',
                          width: 52,
                          height: 52,
                        ),
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ],
    );
  }
}
