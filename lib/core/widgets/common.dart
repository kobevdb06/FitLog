import 'dart:math';

import 'package:flutter/material.dart';

import '../formatting/formatters.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'fitlog_mark.dart';

/// The one empty state used everywhere: a title, one sentence, one button.
/// What a screen shows when its data did not load: a sentence and a way to
/// try again. It was the raw error, centred, and nothing else, on fourteen
/// screens (DECISIONS 291). The error itself stays, small, for a report.
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 40,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Dit lukte niet',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Er ging iets mis bij het laden. Probeer het opnieuw.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '$error',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.xl),
              FilledButton(
                onPressed: onRetry,
                child: const Text('Opnieuw proberen'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 30,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.xl),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.title, {
    super.key,
    this.action,
    this.note,
    this.padding,
  });

  final String title;

  /// What the numbers below are: on the right, or on a line of its own where
  /// large letters leave no room beside the title.
  final String? note;
  final Widget? action;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding:
          padding ??
          const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.sm,
          ),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.md,
              children: [
                Text(
                  // A month or a day comes in small letters; as a heading it
                  // starts with a capital.
                  Formatters.capitalised(title),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 18,
                    letterSpacing: -0.2,
                  ),
                ),
                if (note case final note?)
                  Text(
                    note,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// A row of [StatTile]s that share the width, with their numbers on one
/// line.
///
/// Aligned at the top, not centred: a tile whose caption runs to two lines
/// is taller, and centring it pushed its number below its neighbours'. With
/// room between the columns, so two long captions never run into each other.
class StatRow extends StatelessWidget {
  const StatRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        // One size for all of them: with only the long one smaller, "1 u 4
        // min" looked like it mattered less than the number beside it.
        final column =
            (box.maxWidth - AppSpacing.md * (children.length - 1)) /
            children.length;
        var scale = 1.0;
        for (final tile in children.whereType<StatTile>()) {
          final width = textWidth(
            context,
            tile.value,
            Theme.of(context).textTheme.headlineSmall,
          );
          // A hair smaller than exactly fitting, or rounding breaks it.
          if (width > column) scale = min(scale, column / width * 0.98);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) const SizedBox(width: AppSpacing.md),
              Expanded(child: child is StatTile ? child._scaled(scale) : child),
            ],
          ],
        );
      },
    );
  }
}

/// How wide [text] is on one line, in the letters it is shown in.
double textWidth(BuildContext context, String text, TextStyle? style) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// Whether every word of [text] fits [width] without being broken.
bool wordsFit(
  BuildContext context,
  String text,
  TextStyle? style,
  double width,
) => text.split(' ').every((word) => textWidth(context, word, style) <= width);

/// A quiet link to everything behind a card: `Alle nachten ›`.
///
/// Without [onTap] it is only the words, for a card that is tappable as a
/// whole already.
class MoreLink extends StatelessWidget {
  const MoreLink(this.label, {super.key, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final words = Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.sm,
        horizontal: AppSpacing.xs,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Icon(
            Icons.chevron_right,
            size: 18,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
    return Align(
      alignment: Alignment.centerRight,
      child: onTap == null
          ? words
          : InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTouch,
                ),
                child: Center(widthFactor: 1, child: words),
              ),
            ),
    );
  }
}

/// A number with a caption, used on the dashboard and the summary.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.value,
    required this.label,
    this.icon,
    this.emphasis = false,
  }) : _scale = 1;

  const StatTile._({
    super.key,
    required this.value,
    required this.label,
    required this.icon,
    required this.emphasis,
    required this._scale,
  });

  final String value;
  final String label;
  final IconData? icon;
  final bool emphasis;

  /// How much smaller the number is, set by the [StatRow] it stands in.
  final double _scale;

  StatTile _scaled(double scale) => StatTile._(
    key: key,
    value: value,
    label: label,
    icon: icon,
    emphasis: emphasis,
    scale: scale,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.headlineSmall?.copyWith(
      color: emphasis ? AppColors.accentOf(context) : null,
      fontSize: theme.textTheme.headlineSmall!.fontSize! * _scale,
    );

    // A full line high, whatever the number shrinks to, and a shrunk one at
    // the bottom of it: on the same line as its neighbours, the way a
    // smaller word sits in a sentence, and its label level with theirs.
    final line = TextPainter(
      text: TextSpan(
        text: value,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final lineHeight = line.height;
    line.dispose();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: AppSpacing.xs),
        ],
        // Shrunk rather than cut off: "150 bpm" with an ellipsis is a
        // different number.
        SizedBox(
          height: lineHeight,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.bottomLeft,
            child: Text(value, style: style, maxLines: 1),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// The name of a column over a table of sets: on one line, and smaller
/// when the column is too narrow for it. At text 2.0 "SET" broke into "SE"
/// over "T" (DECISIONS 307).
class ColumnLabel extends StatelessWidget {
  const ColumnLabel(
    this.label, {
    super.key,
    this.style,
    this.alignment = Alignment.center,
  });

  final String label;
  final TextStyle? style;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: Text(label, style: style, maxLines: 1, softWrap: false),
  );
}

/// A padded card: no border, unless [borderColor] gives it one to say
/// something, and in light mode a soft shadow.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(AppSpacing.radiusLg);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: AppColors.cardShadowOf(context),
      ),
      child: Material(
        color: theme.colorScheme.surface,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: borderColor == null
                  ? null
                  : Border.all(color: borderColor!),
            ),
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// The coloured badge that stands in for an exercise image.
class MuscleAvatar extends StatelessWidget {
  const MuscleAvatar({
    super.key,
    required this.muscle,
    this.size = 40,
    this.label,
  });

  final String? muscle;
  final double size;

  /// Defaults to the first two letters of the muscle name.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = AppColors.forMuscle(muscle);
    // On the light background the muscle's own colour was 1.8:1 to 2.9:1:
    // the letters go darker until they read (DECISIONS 305).
    final letters = theme.brightness == Brightness.light
        ? AppColors.readableOn(
            color,
            Color.alphaBlend(
              color.withValues(alpha: 0.18),
              theme.colorScheme.surface,
            ),
          )
        : color;
    final text =
        label ??
        (muscle == null || muscle!.isEmpty
            ? '?'
            : muscle!.substring(0, muscle!.length >= 2 ? 2 : 1).toUpperCase());

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(size / 4),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: letters,
          fontWeight: FontWeight.w600,
          fontSize: size * 0.34,
        ),
      ),
    );
  }
}

/// A form field that opens a sheet instead of typing into it.
///
/// Shaped like the text fields around it so the form reads as one thing, and
/// carrying the same mark the choice will have everywhere else once it is made.
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.text,
    required this.onTap,
    this.leading,
    this.muted = false,
  });

  final String label;
  final String text;
  final VoidCallback onTap;
  final Widget? leading;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: Icon(
            Icons.expand_more,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Text(
                text,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: muted ? theme.colorScheme.onSurfaceVariant : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The amber marker used wherever a personal record shows up.
class PrBadge extends StatelessWidget {
  const PrBadge({super.key, this.label = 'PR', this.compact = false});

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 5 : AppSpacing.sm,
        vertical: compact ? 1 : 3,
      ),
      decoration: BoxDecoration(
        color: AppColors.record.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.emoji_events_outlined,
            size: compact ? 11 : 14,
            color: AppColors.recordOf(context),
          ),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              color: AppColors.recordOf(context),
              fontWeight: FontWeight.w600,
              fontSize: compact ? 10 : 12,
            ),
          ),
        ],
      ),
    );
  }
}

/// A short explanatory strip, used on the security screens.
class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.message,
    this.icon = Icons.info_outline,
    this.color,
  });

  final String message;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = color ?? theme.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        // Only what is wrong or asks for something has a colour of its own.
        color: color == null
            ? theme.colorScheme.surface
            : tint.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: tint),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(color: tint),
            ),
          ),
        ],
      ),
    );
  }
}

/// A full-screen spinner used while the gate is deciding what to show.
class AppLoadingScreen extends StatelessWidget {
  const AppLoadingScreen({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FitLogLogo(size: 72),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.lg),
              Text(
                message!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The wordmark. Deliberately static: no splash animation.
class FitLogLogo extends StatelessWidget {
  const FitLogLogo({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FitLogMark(size: size),
        SizedBox(height: size * 0.22),
        Text(
          'FitLog',
          style: TextStyle(
            fontSize: size * 0.32,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

/// Shown where a progress photo used to be.
///
/// A row can outlive its file - a restore that dropped a file, a manual
/// cleanup - and the grid has to stay usable instead of throwing.
class MissingPhotoPlaceholder extends StatelessWidget {
  const MissingPhotoPlaceholder({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      color: theme.colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.image_not_supported_outlined,
            color: theme.colorScheme.onSurfaceVariant,
            size: compact ? 18 : 24,
          ),
          if (!compact) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Bestand weg',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// What a card is, small above it: `Voorstel: routine`.
class CardLabel extends StatelessWidget {
  const CardLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
  );
}
