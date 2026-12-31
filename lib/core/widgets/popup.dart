import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../theme/wallpaper.dart';

/// Below this width a popup rises from the bottom, near the thumb; from it on
/// it is a box in the middle.
const popupWideFrom = 600.0;

const _barrier = Color(0x730A0E24);

/// The colours of a popup, made from the theme: solid, so that nothing of the
/// page shines through.
({Color panel, Color field}) popupColors(ThemeData t) {
  final dark = t.brightness == Brightness.dark;
  final base = (t.extension<WallpaperTheme>()?.bottom ?? t.colorScheme.surface)
      .withValues(alpha: 1);
  final panel = Color.alphaBlend(
    Colors.white.withValues(alpha: dark ? 0.06 : 0.86),
    base,
  );
  return (
    panel: panel,
    field: Color.alphaBlend(
      t.colorScheme.onSurface.withValues(alpha: dark ? 0.09 : 0.06),
      panel,
    ),
  );
}

/// Opens a [Popup]. Every popup of the app goes through here.
///
/// [form] = the person types or chooses several things in it: a tap outside
/// or a swipe down must not throw that away, so only the close button, Back
/// and the buttons of the popup end it.
Future<T?> showPopup<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool form = false,
}) {
  if (MediaQuery.sizeOf(context).width < popupWideFrom) {
    return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: !form,
      enableDrag: !form,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      barrierColor: _barrier,
      elevation: 0,
      shape: const RoundedRectangleBorder(),
      builder: builder,
    );
  }
  return showDialog<T>(
    context: context,
    barrierDismissible: !form,
    barrierColor: _barrier,
    builder: builder,
  );
}

/// The one look of all popups: a title with a close button (or an [icon]
/// above a question), [children], and at the end one [main] button, with
/// [side] beside it.
class Popup extends StatelessWidget {
  const Popup({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.danger = false,
    this.closable = true,
    this.maxWidth = 440,
    this.children = const [],
    this.main,
    this.side,
    this.equalButtons = false,
  });

  final String title;
  final String? subtitle;

  /// Shown in a round badge above the title.
  final IconData? icon;

  /// Red badge: something is deleted or replaced.
  final bool danger;

  /// Shows the close button.
  final bool closable;
  final double maxWidth;
  final List<Widget> children;
  final Widget? main;
  final Widget? side;

  /// Both buttons get the same width (questions).
  final bool equalButtons;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final scheme = t.colorScheme;
    final colors = popupColors(t);
    final media = MediaQuery.of(context);
    final sheet = ModalRoute.of(context) is ModalBottomSheetRoute;
    final narrow = media.size.width < popupWideFrom;

    final heading = Text(
      title,
      style: t.textTheme.titleLarge?.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
    );
    final note = subtitle == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              subtitle!,
              style: t.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.45,
                letterSpacing: 0,
              ),
            ),
          );

    final pad = narrow ? 22.0 : 26.0;
    final buttons = main == null && side == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 24),
            child: _Buttons(main: main, side: side, equal: equalButtons),
          );
    // The buttons stay in sight while a long popup scrolls, unless there is
    // hardly any room (keyboard open, phone on its side).
    final pinned =
        buttons != null && media.size.height - media.viewInsets.bottom > 480;

    final panel = Material(
      color: colors.panel,
      elevation: 0,
      borderRadius: BorderRadius.circular(32),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(pad, pad, pad, pinned ? 0 : pad),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (icon != null) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: danger
                              ? scheme.error.withValues(alpha: 0.13)
                              : colors.field,
                        ),
                        child: Icon(
                          icon,
                          size: 26,
                          color: danger ? scheme.error : scheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(top: closable ? 7 : 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [heading, ?note],
                          ),
                        ),
                      ),
                      if (closable) ...[
                        const SizedBox(width: 12),
                        IconButton(
                          tooltip: 'Close',
                          icon: const Icon(CupertinoIcons.xmark, size: 18),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                      ],
                    ],
                  ),
                  if (children.isNotEmpty) const SizedBox(height: 16),
                  ...children,
                  if (buttons != null && !pinned) buttons,
                ],
              ),
            ),
          ),
          if (buttons != null && pinned)
            Padding(
              padding: EdgeInsets.fromLTRB(pad, 0, pad, pad),
              child: buttons,
            ),
        ],
      ),
    );

    return AnimatedPadding(
      duration: const Duration(milliseconds: 120),
      padding: media.viewInsets,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(sheet ? 8 : 20),
          child: Align(
            alignment: sheet ? Alignment.bottomCenter : Alignment.center,
            heightFactor: sheet ? 1 : null,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Semantics(
                scopesRoute: true,
                namesRoute: true,
                explicitChildNodes: true,
                label: title,
                child: Theme(
                  data: _inside(t, colors.panel, colors.field),
                  child: panel,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Soft filled fields, chips and round buttons, the same in every theme.
  static ThemeData _inside(ThemeData t, Color panel, Color field) {
    final scheme = t.colorScheme;
    final label = t.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w500);
    _FieldBorder line(Color c, [double width = 1.8]) => _FieldBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: c, width: width),
    );
    return t.copyWith(
      canvasColor: panel,
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: field,
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        floatingLabelStyle: TextStyle(color: scheme.onSurfaceVariant),
        contentPadding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
        border: line(Colors.transparent, 0),
        enabledBorder: line(Colors.transparent, 0),
        disabledBorder: line(Colors.transparent, 0),
        focusedBorder: line(scheme.primary),
        errorBorder: line(scheme.error, 1.2),
        focusedErrorBorder: line(scheme.error),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide.none,
        showCheckmark: false,
        color: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? scheme.primary : field,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        labelStyle: label?.copyWith(
          color: WidgetStateColor.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? scheme.onPrimary
                : scheme.onSurface,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          backgroundColor: field,
          foregroundColor: scheme.onSurface,
          disabledBackgroundColor: field.withValues(alpha: 0.5),
          shape: const CircleBorder(),
          minimumSize: const Size(44, 44),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: field,
          foregroundColor: scheme.onSurface,
          side: BorderSide.none,
          shape: const StadiumBorder(),
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          textStyle: label,
        ),
      ),
    );
  }
}

/// A rounded field whose label stays inside it, above the text, instead of
/// sitting on the line.
class _FieldBorder extends OutlineInputBorder {
  const _FieldBorder({super.borderSide, super.borderRadius});

  @override
  bool get isOutline => false;

  @override
  _FieldBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => _FieldBorder(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  @override
  _FieldBorder scale(double t) => _FieldBorder(
    borderSide: borderSide.scale(t),
    borderRadius: borderRadius * t,
  );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is _FieldBorder
      ? _FieldBorder(
          borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
          borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!,
        )
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is _FieldBorder
      ? _FieldBorder(
          borderSide: BorderSide.lerp(borderSide, b.borderSide, t),
          borderRadius: BorderRadius.lerp(borderRadius, b.borderRadius, t)!,
        )
      : super.lerpTo(b, t);

  // No gap in the line: there is no label on it.
  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) => super.paint(canvas, rect, textDirection: textDirection);
}

/// The last row of a popup. With large text the buttons go below each other.
class _Buttons extends StatelessWidget {
  const _Buttons({this.main, this.side, required this.equal});

  final Widget? main;
  final Widget? side;
  final bool equal;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final style = FilledButton.styleFrom(
      minimumSize: const Size(64, 52),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    );
    Widget row() {
      final main = this.main, side = this.side;
      if (main == null || side == null) {
        return SizedBox(width: double.infinity, child: main ?? side);
      }
      if (MediaQuery.textScalerOf(context).scale(1) > 1.35) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [main, const SizedBox(height: 8), side],
        );
      }
      return Row(
        children: [
          if (equal) Expanded(child: side) else side,
          const SizedBox(width: 10),
          Expanded(child: main),
        ],
      );
    }

    return Theme(
      data: t.copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: style.merge(t.filledButtonTheme.style),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            minimumSize: const Size(64, 52),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          ).merge(t.textButtonTheme.style),
        ),
      ),
      child: row(),
    );
  }
}

/// The delete button beside "Save" in a form.
class PopupDeleteButton extends StatelessWidget {
  const PopupDeleteButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.error,
    ),
    onPressed: onPressed,
    child: const Text('Delete'),
  );
}

/// Asks one question. True when the person said yes.
Future<bool> askPopup(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String message,
  required String confirm,
  String cancel = 'Cancel',
  bool danger = false,
}) async {
  final ok = await showPopup<bool>(
    context,
    builder: (popup) {
      final t = Theme.of(popup);
      final scheme = t.colorScheme;
      return Popup(
        icon: icon,
        title: title,
        subtitle: message,
        danger: danger,
        closable: false,
        equalButtons: true,
        side: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: popupColors(t).field,
            foregroundColor: scheme.onSurface,
          ),
          onPressed: () => Navigator.pop(popup, false),
          child: Text(cancel, textAlign: TextAlign.center),
        ),
        main: FilledButton(
          style: danger
              ? FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                )
              : null,
          onPressed: () => Navigator.pop(popup, true),
          child: Text(confirm, textAlign: TextAlign.center),
        ),
      );
    },
  );
  return ok ?? false;
}

/// Tells something the person has to know before going on.
Future<void> tellPopup(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String message,
}) => showPopup<void>(
  context,
  builder: (popup) => Popup(
    icon: icon,
    title: title,
    subtitle: message,
    closable: false,
    main: FilledButton(
      onPressed: () => Navigator.pop(popup),
      child: const Text('OK'),
    ),
  ),
);

/// A small heading inside a form.
class PopupLabel extends StatelessWidget {
  const PopupLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 10),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(fontWeight: FontWeight.w600),
    ),
  );
}

/// Two fields beside each other; below each other when the text is large.
class PopupPair extends StatelessWidget {
  const PopupPair(this.first, this.second, {super.key});

  final Widget first, second;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) > 1.35
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, const SizedBox(height: 10), second],
        )
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 10),
            Expanded(child: second),
          ],
        );
}

/// One thing to do or to pick, with its icon in a circle.
class PopupRow extends StatelessWidget {
  const PopupRow({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.danger = false,
    required this.onTap,
  });

  final IconData? icon;
  final String title;
  final String? subtitle;

  /// What is set now, at the end of the row.
  final String? value;
  final Widget? trailing;
  final bool danger;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final scheme = t.colorScheme;
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.35;
    final muted = t.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final now = value == null
        ? null
        : Text(
            value!,
            style: t.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
          );
    return Row(
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    if (icon != null) ...[
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: danger
                              ? scheme.error.withValues(alpha: 0.13)
                              : popupColors(t).field,
                        ),
                        child: Icon(
                          icon,
                          size: 20,
                          color: danger ? scheme.error : scheme.onSurface,
                        ),
                      ),
                      const SizedBox(width: 14),
                    ],
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: t.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: danger ? scheme.error : null,
                            ),
                          ),
                          if (subtitle != null) Text(subtitle!, style: muted),
                          if (large) ?now,
                        ],
                      ),
                    ),
                    if (now != null && !large) ...[
                      const SizedBox(width: 10),
                      now,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// One of a few answers, of which exactly one is on.
class PopupOption extends StatelessWidget {
  const PopupOption({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData? icon;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final scheme = t.colorScheme;
    final field = popupColors(t).field;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: Material(
          color: selected ? scheme.primaryContainer : field,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Row(
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 22),
                      const SizedBox(width: 14),
                    ],
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: t.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              style: t.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      selected
                          ? CupertinoIcons.checkmark_circle_fill
                          : CupertinoIcons.circle,
                      size: 24,
                      color: selected
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round colours to pick from. A dot marks the ones in [used].
class PopupSwatches extends StatelessWidget {
  const PopupSwatches({
    super.key,
    required this.colors,
    required this.selected,
    required this.onPick,
    this.used = const {},
  });

  final List<int> colors;
  final int selected;
  final ValueChanged<int> onPick;
  final Set<int> used;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final c in colors)
        Semantics(
          button: true,
          selected: c == selected,
          label: 'Colour',
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => onPick(c),
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color(c),
              ),
              child: c == selected
                  ? Icon(
                      Icons.check_rounded,
                      size: 24,
                      color:
                          ThemeData.estimateBrightnessForColor(Color(c)) ==
                              Brightness.dark
                          ? Colors.white
                          : const Color(0xFF14182F),
                    )
                  : used.contains(c)
                  ? const CircleAvatar(
                      radius: 4.5,
                      backgroundColor: Colors.white70,
                    )
                  : null,
            ),
          ),
        ),
    ],
  );
}

const _dayNames = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];

/// The seven days, Monday first; [isOn] and [onTap] use 0 = Monday.
class PopupDays extends StatelessWidget {
  const PopupDays({super.key, required this.isOn, required this.onTap});

  final bool Function(int day) isOn;
  final void Function(int day, bool on) onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final scheme = t.colorScheme;
    final field = popupColors(t).field;
    return Row(
      children: [
        for (final (i, name) in _dayNames.indexed) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: Semantics(
              button: true,
              selected: isOn(i),
              child: Material(
                color: isOn(i) ? scheme.primary : field,
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onTap(i, !isOn(i)),
                  child: SizedBox(
                    height: 46,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          name,
                          style: t.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w500,
                            color: isOn(i)
                                ? scheme.onPrimary
                                : scheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// A big value between a minus and a plus button.
class PopupStepper extends StatelessWidget {
  const PopupStepper({
    super.key,
    required this.value,
    required this.note,
    required this.onLess,
    required this.onMore,
  });

  final Widget value;
  final String note;
  final VoidCallback? onLess, onMore;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    Widget button(String tip, IconData icon, VoidCallback? tap) => IconButton(
      tooltip: tip,
      iconSize: 24,
      style: IconButton.styleFrom(minimumSize: const Size(56, 56)),
      icon: Icon(icon),
      onPressed: tap,
    );
    return Column(
      children: [
        Row(
          children: [
            button('Less', CupertinoIcons.minus, onLess),
            const SizedBox(width: 8),
            Expanded(child: value),
            const SizedBox(width: 8),
            button('More', CupertinoIcons.plus, onMore),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          note,
          textAlign: TextAlign.center,
          style: t.textTheme.bodyLarge?.copyWith(
            color: t.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
