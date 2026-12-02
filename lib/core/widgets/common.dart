import 'package:material_ui/material_ui.dart';

import '../constants.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';

/// Centres screen content in a column no wider than [kMaxContentWidth], so
/// layouts stay readable on tablets and in landscape. Phones are unaffected.
class ContentColumn extends StatelessWidget {
  const ContentColumn({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kMaxContentWidth),
        child: child,
      ),
    );
  }
}

/// Large condensed screen title with an optional trailing action.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: Gap.lg, bottom: Gap.md),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: context.text.headlineLarge),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Section title: condensed text, optional text action. No icon, no card.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.actionLabel, this.onAction});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        top: Gap.xl,
        bottom: actionLabel == null ? Gap.sm : 0,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: context.text.headlineSmall),
            ),
          ),
          if (actionLabel != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

/// A number with a one-line caption. The number uses tabular condensed type.
class Metric extends StatelessWidget {
  const Metric({super.key, required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: context.text.displaySmall),
          ),
          const SizedBox(height: 2),
          Text(label, style: context.text.bodySmall),
        ],
      ),
    );
  }
}

/// Two or three [Metric]s side by side, separated by vertical hairlines.
class MetricRow extends StatelessWidget {
  const MetricRow({super.key, required this.metrics});
  final List<Metric> metrics;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < metrics.length; i++) ...[
            if (i > 0)
              Container(
                width: 1,
                color: p.line,
                margin: const EdgeInsets.symmetric(horizontal: Gap.lg),
              ),
            Expanded(child: metrics[i]),
          ],
        ],
      ),
    );
  }
}

/// Subject shape: square (QA), triangle (VARC), diamond (DILR), circle
/// (General). The shape means the subject is identifiable without colour.
class SubjectMark extends StatelessWidget {
  const SubjectMark(this.subject, {super.key, this.size = 10});
  final CatSubject subject;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _SubjectPainter(subject, context.pal.subject(subject)),
        ),
      ),
    );
  }
}

class _SubjectPainter extends CustomPainter {
  _SubjectPainter(this.subject, this.color);
  final CatSubject subject;
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true;
    switch (subject) {
      case CatSubject.qa:
        canvas.drawRect(Rect.fromLTWH(0.5, 0.5, s.width - 1, s.height - 1), paint);
      case CatSubject.varc:
        canvas.drawPath(
          Path()
            ..moveTo(s.width / 2, 0)
            ..lineTo(s.width, s.height)
            ..lineTo(0, s.height)
            ..close(),
          paint,
        );
      case CatSubject.dilr:
        canvas.drawPath(
          Path()
            ..moveTo(s.width / 2, 0)
            ..lineTo(s.width, s.height / 2)
            ..lineTo(s.width / 2, s.height)
            ..lineTo(0, s.height / 2)
            ..close(),
          paint,
        );
      case CatSubject.general:
        canvas.drawCircle(
            Offset(s.width / 2, s.height / 2), s.width / 2 - 0.5, paint);
    }
  }

  @override
  bool shouldRepaint(_SubjectPainter old) =>
      old.subject != subject || old.color != color;
}

/// Shape + short name. The label always accompanies the colour.
class SubjectTag extends StatelessWidget {
  const SubjectTag(this.subject, {super.key, this.style});
  final CatSubject subject;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SubjectMark(subject),
        const SizedBox(width: 8),
        Text(subject.shortName, style: style ?? context.text.labelMedium),
      ],
    );
  }
}

/// A 56 dp list row: title, optional subtitle, optional leading/trailing, a
/// hairline underneath. The basic unit for tasks, topics, sessions, mocks and
/// settings; replaces a card per item.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.subtitleStyle,
    this.titleStyle,
    this.leading,
    this.trailing,
    this.onTap,
    this.divider = true,
    this.enabled = true,
    this.semanticLabel,
  });

  final String title;
  final String? subtitle;
  final TextStyle? subtitleStyle;
  final TextStyle? titleStyle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool divider;
  final bool enabled;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final body = Container(
      constraints: const BoxConstraints(minHeight: 56),
      decoration: BoxDecoration(
        border: divider ? Border(bottom: BorderSide(color: p.line)) : null,
      ),
      padding: const EdgeInsets.symmetric(vertical: Gap.sm),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: Gap.md)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: (titleStyle ?? context.text.titleMedium)!.copyWith(
                    color: enabled ? null : p.textFaint,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: subtitleStyle ?? context.text.bodySmall),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: Gap.md), trailing!],
        ],
      ),
    );
    return Semantics(
      label: semanticLabel,
      container: semanticLabel != null,
      excludeSemantics: semanticLabel != null,
      button: onTap != null,
      enabled: enabled,
      onTap: enabled ? onTap : null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: body,
        ),
      ),
    );
  }
}

/// The one memorable element: a full-width primary slab with a condensed
/// label. Used for "Start" on Today and Focus.
class PrimarySlab extends StatelessWidget {
  const PrimarySlab({
    super.key,
    required this.label,
    required this.onPressed,
    this.caption,
    this.icon = Icons.play_arrow_rounded,
  });

  final String label;
  final String? caption;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final enabled = onPressed != null;
    final fg = enabled ? p.onPrimary : p.textFaint;
    return Semantics(
      button: true,
      enabled: enabled,
      label: caption == null ? label : '$label. $caption',
      excludeSemantics: true,
      onTap: onPressed,
      child: Material(
        color: enabled ? p.primary : p.raised,
        borderRadius: BorderRadius.circular(Radii.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 68),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: Gap.lg, vertical: Gap.md),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            label,
                            style:
                                context.text.headlineMedium!.copyWith(color: fg),
                          ),
                        ),
                        if (caption != null)
                          Text(
                            caption!,
                            style: context.text.bodySmall!.copyWith(color: fg),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Gap.md),
                  Icon(icon, size: 36, color: fg),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Text-first empty state with at most one action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: context.text.titleMedium),
          const SizedBox(height: Gap.xs),
          Text(message,
              style: context.text.bodyMedium!.copyWith(color: p.textMuted)),
          if (actionLabel != null) ...[
            const SizedBox(height: Gap.md),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

/// Inline error shown in place of a screen's content.
class LoadError extends StatelessWidget {
  const LoadError(this.what, {super.key});
  final String what;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(Gap.screen),
      child: EmptyState(
        title: 'Could not load $what',
        message: 'Close and reopen the app. Your data has not been deleted.',
      ),
    );
  }
}

/// Spinner sized for a button label.
class ButtonSpinner extends StatelessWidget {
  const ButtonSpinner({super.key, this.color});
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(
        strokeWidth: 2.5,
        color: color ?? Theme.of(context).colorScheme.onPrimary,
      ),
    );
  }
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final p = context.pal;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
        side: BorderSide(color: p.line),
      ),
      title: Text(title, style: ctx.text.headlineSmall),
      content: Text(message, style: ctx.text.bodyMedium),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          style: TextButton.styleFrom(foregroundColor: p.textMuted),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(
              foregroundColor: destructive ? p.danger : p.mark),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Builds the app's snack bar. `persist: false` is deliberate: since Flutter
/// 3.29 a snack bar that has an action stays on screen until dismissed unless
/// `persist` is set, which is why "Task deleted / Undo" never went away.
SnackBar appSnackBar(
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
}) =>
    SnackBar(
      content: Text(message),
      persist: false,
      duration: Duration(seconds: actionLabel == null ? 4 : 6),
      action: actionLabel == null
          ? null
          : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
    );

/// Shows [message] in place of any snack bar already visible.
void showMessage(BuildContext context, String message,
    {String? actionLabel, VoidCallback? onAction}) =>
    showMessageOn(ScaffoldMessenger.of(context), message,
        actionLabel: actionLabel, onAction: onAction);

/// Same as [showMessage] for code that grabbed the messenger before an
/// `await` or a route pop.
void showMessageOn(ScaffoldMessengerState messenger, String message,
    {String? actionLabel, VoidCallback? onAction}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
        appSnackBar(message, actionLabel: actionLabel, onAction: onAction));
}

/// Number text style for a row's trailing value (see [numberStyle]).
TextStyle rowValueStyle(BuildContext context, {Color? color}) =>
    numberStyle(context, size: 22, color: color);
