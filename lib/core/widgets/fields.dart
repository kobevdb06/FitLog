import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';

/// Fields on a sheet, in a dialog or on a card: a step lighter than on the
/// page and flat, or they would not be there to see.
class RaisedFields extends StatelessWidget {
  const RaisedFields({super.key, required this.child});

  final Widget child;

  static bool of(BuildContext context) =>
      Theme.of(context).inputDecorationTheme.fillColor ==
      Theme.of(context).colorScheme.surfaceContainerHighest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: AppTheme.fields(
          fill: theme.colorScheme.surfaceContainerHighest,
          hint: theme.inputDecorationTheme.hintStyle,
          name: WidgetStateTextStyle.resolveWith(
            (states) => TextStyle(
              color: states.contains(WidgetState.error)
                  ? theme.colorScheme.error
                  : !states.contains(WidgetState.focused)
                  ? theme.colorScheme.onSurfaceVariant
                  : typingColour(context, raised: true),
            ),
          ),
        ),
      ),
      child: child,
    );
  }
}

/// The name of the field you are typing in.
Color typingColour(BuildContext context, {bool? raised}) =>
    Theme.of(context).brightness == Brightness.light &&
        (raised ?? RaisedFields.of(context))
    ? AppColors.lightAccentInk
    : AppColors.accentOf(context);

/// What is wrong with a field, right under it.
class FieldError extends StatelessWidget {
  const FieldError(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colour = AppColors.dangerOf(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.error_outline, size: 18, color: colour),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colour),
          ),
        ),
      ],
    );
  }
}

/// What you can type in a field for a number.
final numberInput = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];

/// Numbers that belong together, on one card: a [NumberRow] each.
class NumberCard extends StatelessWidget {
  const NumberCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final raised = RaisedFields.of(context);
    final radius = BorderRadius.circular(AppSpacing.radiusLg);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: raised ? null : AppColors.cardShadowOf(context),
      ),
      child: Material(
        color: raised ? scheme.surfaceContainerHighest : scheme.surface,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  // The line of a card is the colour of a lighter plane.
                  color: raised
                      ? scheme.onSurface.withValues(alpha: 0.08)
                      : null,
                ),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// One number: its name on the left, and on the right the number itself. A
/// tap anywhere on the row starts typing.
class NumberRow extends StatefulWidget {
  const NumberRow({
    super.key,
    required this.controller,
    required this.label,
    this.suffix,
    this.optional = false,
    this.autofocus = false,
    this.focusNode,
    this.error,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? suffix;

  /// Says that it may stay empty, while it is.
  final bool optional;
  final bool autofocus;
  final FocusNode? focusNode;
  final String? error;
  final ValueChanged<String>? onChanged;

  @override
  State<NumberRow> createState() => _NumberRowState();
}

class _NumberRowState extends State<NumberRow> {
  FocusNode? _own;
  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return InkWell(
      onTap: _focus.requestFocus,
      excludeFromSemantics: true,
      canRequestFocus: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: ListenableBuilder(
          listenable: Listenable.merge([_focus, widget.controller]),
          builder: (context, _) {
            final typing = _focus.hasFocus;
            final filled = typing || widget.controller.text.isNotEmpty;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 54),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: ExcludeSemantics(
                          child: Text(
                            widget.label,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: widget.error != null
                                  ? AppColors.dangerOf(context)
                                  : typing
                                  ? typingColour(context)
                                  : null,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        flex: 2,
                        child: Semantics(
                          label: widget.suffix == null
                              ? widget.label
                              : '${widget.label}, ${widget.suffix}',
                          child: TextField(
                            controller: widget.controller,
                            focusNode: _focus,
                            autofocus: widget.autofocus,
                            onChanged: widget.onChanged,
                            textAlign: TextAlign.end,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: numberInput,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontSize: 18,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.md,
                              ),
                              hintText: widget.optional && !typing
                                  ? 'mag leeg'
                                  : null,
                              hintStyle: muted,
                            ),
                          ),
                        ),
                      ),
                      if (widget.suffix != null &&
                          (filled || !widget.optional)) ...[
                        const SizedBox(width: 5),
                        ExcludeSemantics(
                          child: Text(widget.suffix!, style: muted),
                        ),
                      ],
                    ],
                  ),
                ),
                if (widget.error case final error?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: FieldError(error),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
