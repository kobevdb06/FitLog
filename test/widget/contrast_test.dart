import 'dart:math' as math;

import 'package:fitlog/core/theme/field_border.dart';
import 'package:fitlog/core/widgets/fields.dart';
import 'package:fitlog/core/theme/app_colors.dart';
import 'package:fitlog/core/theme/app_theme.dart';
import 'package:fitlog/core/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The contrast ratio of WCAG 2: 1:1 for the same colour, 21:1 for black on
/// white. Text needs 4.5:1; borders, icons and lines need 3:1.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Colours you can read, in light mode as well (DECISIONS 305).
void main() {
  final light = AppTheme.light;
  final dark = AppTheme.dark;

  /// [read] run inside [theme], for the colours that depend on it.
  Future<T> inTheme<T>(
    WidgetTester tester,
    ThemeData theme,
    T Function(BuildContext context) read,
  ) async {
    late T value;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Builder(
          builder: (context) {
            value = read(context);
            return const SizedBox();
          },
        ),
      ),
    );
    return value;
  }

  test('the text on a filled button reaches 4.5:1, in both modes', () {
    for (final theme in [light, dark]) {
      final fill = theme.filledButtonTheme.style!.backgroundColor!.resolve({})!;
      final text = theme.filledButtonTheme.style!.foregroundColor!.resolve({})!;
      expect(contrast(text, fill), greaterThanOrEqualTo(4.5));
    }
    expect(
      contrast(Colors.white, AppColors.dangerFill),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      contrast(Colors.white, AppColors.accentFill),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('text on the soft blue, on a quiet button and muted on a card '
      'reaches 4.5:1, in both modes', () {
    for (final theme in [light, dark]) {
      final scheme = theme.colorScheme;
      for (final (text, ground) in [
        (scheme.onPrimaryContainer, scheme.primaryContainer),
        (scheme.onPrimary, scheme.primary),
        (scheme.onSurface, scheme.surfaceContainerHighest),
        (scheme.onSurfaceVariant, scheme.surface),
        (scheme.onSurfaceVariant, theme.scaffoldBackgroundColor),
        (scheme.primary, theme.scaffoldBackgroundColor),
        (scheme.primary, scheme.surface),
        (scheme.error, scheme.surface),
      ]) {
        expect(
          contrast(text, ground),
          greaterThanOrEqualTo(4.5),
          reason: '${theme.brightness}: $text on $ground',
        );
      }
    }
  });

  testWidgets('in light mode the accent, green, amber and red read at '
      '4.5:1, on a card and on the background', (tester) async {
    final colours = await inTheme(
      tester,
      light,
      (context) => [
        AppColors.accentOf(context),
        AppColors.successOf(context),
        AppColors.recordOf(context),
        AppColors.dangerOf(context),
        Theme.of(context).colorScheme.primary,
        Theme.of(context).colorScheme.error,
      ],
    );
    for (final colour in colours) {
      for (final ground in [
        light.colorScheme.surface,
        AppColors.lightBackground,
      ]) {
        expect(
          contrast(colour, ground),
          greaterThanOrEqualTo(4.5),
          reason: '$colour on $ground',
        );
      }
    }
  });

  testWidgets('in dark mode they stay as they were', (tester) async {
    final colours = await inTheme(
      tester,
      dark,
      (context) => [
        AppColors.accentOf(context),
        AppColors.successOf(context),
        AppColors.recordOf(context),
        AppColors.dangerOf(context),
      ],
    );
    expect(colours, [
      AppColors.accent,
      AppColors.success,
      AppColors.record,
      AppColors.danger,
    ]);
  });

  /// It has no border any more, but the plane and shadow of a card, and a name
  /// that is always there (DECISIONS 397).
  testWidgets('the name in a field reads at 4.5:1, on the page and on a '
      'sheet', (tester) async {
    for (final theme in [light, dark]) {
      expect(theme.inputDecorationTheme.enabledBorder, isA<FieldBorder>());
      for (final raised in [false, true]) {
        for (final (error, typing) in [
          (null, false),
          (null, true),
          ('Fout', false),
        ]) {
          final focus = FocusNode();
          final field = TextField(
            key: ValueKey((theme.brightness, raised, error, typing)),
            controller: TextEditingController(text: 'Fly'),
            focusNode: focus,
            decoration: InputDecoration(labelText: 'Naam', errorText: error),
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(body: raised ? RaisedFields(child: field) : field),
            ),
          );
          if (typing) focus.requestFocus();
          await tester.pumpAndSettle();
          final scheme = theme.colorScheme;
          final name = tester.renderObject<RenderParagraph>(find.text('Naam'));
          expect(
            contrast(
              name.text.style!.color!,
              raised ? scheme.surfaceContainerHighest : scheme.surface,
            ),
            greaterThanOrEqualTo(4.5),
            reason: '${theme.brightness}, raised $raised, $error, $typing',
          );
        }
      }
    }
  });

  test('a switch that is off has an edge of 3:1', () {
    for (final theme in [light, dark]) {
      final edge = theme.switchTheme.trackOutlineColor!.resolve({})!;
      expect(
        contrast(edge, theme.colorScheme.surface),
        greaterThanOrEqualTo(3),
        reason: '${theme.brightness}',
      );
    }
  });

  testWidgets('the letters of a muscle read at 4.5:1 in light mode', (
    tester,
  ) async {
    for (final muscle in AppColors.muscleColors.keys) {
      await tester.pumpWidget(
        MaterialApp(
          theme: light,
          home: Scaffold(body: MuscleAvatar(muscle: muscle)),
        ),
      );
      final text = tester.widget<Text>(
        find.descendant(
          of: find.byType(MuscleAvatar),
          matching: find.byType(Text),
        ),
      );
      final box =
          tester
                  .widget<Container>(
                    find.descendant(
                      of: find.byType(MuscleAvatar),
                      matching: find.byType(Container),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      final ground = Color.alphaBlend(box.color!, light.colorScheme.surface);
      expect(
        contrast(text.style!.color!, ground),
        greaterThanOrEqualTo(4.5),
        reason: muscle,
      );
    }
  });
}
