import 'dart:ui';

import 'package:fitlog/core/theme/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (name, ground) in [
    ('dark', AppColors.darkSurface),
    ('light', AppColors.lightSurface),
  ]) {
    test('every superset colour reads on a $name card', () {
      for (final colour in AppColors.supersets) {
        final letters = AppColors.readableOn(colour, ground);
        expect(
          AppColors.contrast(letters, ground),
          greaterThanOrEqualTo(4.5),
          reason: '$colour became $letters',
        );
      }
    });
  }

  test('a colour that already reads stays as it is', () {
    const teal = Color(0xFF00A9A5);
    expect(AppColors.readableOn(teal, AppColors.darkSurface), teal);
  });
}
