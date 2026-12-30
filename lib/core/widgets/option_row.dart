import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

/// One line to pick from a list. What is chosen lies on a plane of its own,
/// with a check mark on the right: the same in every list (DECISIONS 398).
///
/// Lines that do something else in that same list, such as making a new one,
/// are this too, with [selected] false, so they line up.
class OptionRow extends StatelessWidget {
  const OptionRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.value,
    this.selected = false,
    required this.onTap,
  });

  final Widget? leading;
  final String title;
  final String? subtitle;

  /// Something short on the right, such as a unit.
  final String? value;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Material(
        color: selected ? choicePlane(context) : Colors.transparent,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          minTileHeight: 52,
          minVerticalPadding: 10,
          leading: leading,
          title: Text(
            title,
            style: selected
                ? const TextStyle(fontWeight: FontWeight.w600)
                : null,
          ),
          subtitle: subtitle == null ? null : Text(subtitle!),
          selected: selected,
          selectedColor: scheme.onSurface,
          trailing: value == null && !selected
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.md,
                  children: [
                    if (value case final value?)
                      Text(
                        value,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    if (selected) const Icon(Icons.check),
                  ],
                ),
          onTap: onTap,
        ),
      ),
    );
  }
}

/// The plane under what is chosen. On a sheet and on a card it is the lighter
/// plane; a menu is that plane itself, and takes a veil.
Color choicePlane(BuildContext context, {bool inMenu = false}) {
  final scheme = Theme.of(context).colorScheme;
  return inMenu
      ? scheme.onSurface.withValues(alpha: 0.08)
      : scheme.surfaceContainerHighest;
}

/// A line in a menu of choices, looking like [OptionRow].
PopupMenuItem<T> checkedItem<T>(
  BuildContext context, {
  required T value,
  required String label,
  required bool checked,
}) => PopupMenuItem(
  value: value,
  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
  child: Semantics(
    selected: checked,
    child: Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: checked ? choicePlane(context, inMenu: true) : null,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: checked
                  ? const TextStyle(fontWeight: FontWeight.w600)
                  : null,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          if (checked)
            Icon(
              Icons.check,
              size: 20,
              color: Theme.of(context).colorScheme.onSurface,
            )
          else
            const SizedBox(width: 20),
        ],
      ),
    ),
  ),
);
