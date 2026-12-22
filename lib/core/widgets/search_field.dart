import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

/// The one field you search with, the same everywhere: a pill without a
/// border, and a cross to empty it once something is in it.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.onCard = false,
  });

  final TextEditingController controller;
  final String hint;

  /// Also called with nothing in it, by the cross.
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  /// On a card or in the panel, rather than on the page: it takes the other
  /// one's colour, or it would not be there to see.
  final bool onCard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    const shape = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(100)),
      borderSide: BorderSide.none,
    );
    return ValueListenableBuilder(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        autofocus: autofocus,
        textInputAction: TextInputAction.search,
        style: theme.textTheme.bodyMedium,
        decoration: InputDecoration(
          hintText: hint,
          hintMaxLines: 1,
          hintStyle: theme.textTheme.bodyMedium?.copyWith(color: muted),
          fillColor: onCard && theme.brightness == Brightness.dark
              ? theme.scaffoldBackgroundColor
              : theme.brightness == Brightness.dark
              ? theme.colorScheme.surface
              : theme.colorScheme.surfaceContainerHighest,
          border: shape,
          enabledBorder: shape,
          focusedBorder: shape,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: AppSpacing.xs),
            child: Icon(Icons.search, size: 20, color: muted),
          ),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Zoekterm wissen',
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
        ),
        onChanged: onChanged,
        onSubmitted: onSubmitted,
      ),
    );
  }
}
