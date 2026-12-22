import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'colour_wheel.dart';

/// The dot that shows a routine's colour, and stands in for one that has none.
class ColourDot extends StatelessWidget {
  const ColourDot({super.key, required this.colorIndex, this.size = 12});

  final int? colorIndex;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colour = AppColors.routineColor(colorIndex);
    if (colour != null) return EdgedDot(colour: colour, size: size);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.edgeOf(context)),
      ),
    );
  }
}

/// The colours a routine can be given: none first, then the ones of the app,
/// and last the wheel for one of your own.
class ColourPicker extends StatelessWidget {
  const ColourPicker({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.name,
  });

  final int? selected;
  final ValueChanged<int?> onChanged;

  /// What gets the colour, for the preview next to the wheel.
  final String name;

  static const _names = [
    'Blauw',
    'Groenblauw',
    'Groen',
    'Amber',
    'Roze',
    'Paars',
    'Rood',
    'Grijs',
  ];

  Future<void> _own(BuildContext context) async {
    final picked = await pickOwnColour(
      context,
      initial: AppColors.routineColor(selected),
      name: name,
    );
    if (picked != null) onChanged(AppColors.ownRoutineColour(picked));
  }

  @override
  Widget build(BuildContext context) {
    final own = AppColors.isOwnRoutineColour(selected);
    final swatches = [
      _Swatch(
        label: 'Geen kleur',
        selected: AppColors.routineColor(selected) == null,
        onTap: () => onChanged(null),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.edgeOf(context), width: 1.5),
          ),
          child: Icon(
            Icons.remove,
            size: 16,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      for (final (i, colour) in AppColors.routinePalette.indexed)
        _Swatch(
          label: _names[i],
          selected: selected == i,
          onTap: () => onChanged(i),
          child: DecoratedBox(
            decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
          ),
        ),
      _Swatch(
        label: own
            ? 'Eigen kleur, ${colourName(Color(selected!))}'
            : 'Eigen kleur',
        selected: own,
        onTap: () => _own(context),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: SweepGradient(colors: kHues),
          ),
          child: Center(
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: own
                    ? Color(selected!)
                    : Theme.of(context).colorScheme.surface,
              ),
            ),
          ),
        ),
      ),
    ];
    const perRow = 5;
    return Column(
      children: [
        for (var at = 0; at < swatches.length; at += perRow)
          Row(
            children: [
              for (final swatch in swatches.skip(at).take(perRow))
                Expanded(child: Center(child: swatch)),
            ],
          ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    button: true,
    selected: selected,
    inMutuallyExclusiveGroup: true,
    child: InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: SizedBox.square(
        dimension: AppSpacing.minTouch,
        child: Center(
          child: Container(
            width: 40,
            height: 40,
            padding: EdgeInsets.all(selected ? 3 : 5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: selected
                  ? Border.all(
                      color: Theme.of(context).colorScheme.onSurface,
                      width: 2,
                    )
                  : null,
            ),
            child: SizedBox.expand(child: child),
          ),
        ),
      ),
    ),
  );
}
