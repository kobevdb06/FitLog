import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../nutrition/domain/nutrition_format.dart';

/// Whether FitLog keeps track of what you eat, and your daily targets
/// (DECISIONS 320).
class NutritionSettingsScreen extends ConsumerWidget {
  const NutritionSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    if (settings == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    Future<void> update(AppSettingsTableCompanion changes) =>
        ref.read(databaseProvider).settingsDao.updateSettings(changes);

    Future<void> target(
      String title,
      String unit,
      double? current,
      AppSettingsTableCompanion Function(double?) write,
    ) async {
      final text = await promptForText(
        context,
        title: title,
        initialValue: fieldNumber(current),
        hintText: 'Leeg voor geen doel',
      );
      if (text == null) return;
      if (text.trim().isEmpty) return update(write(null));
      final value = parseNutritionNumber(text, above0: true);
      if (value == null) {
        if (context.mounted) {
          showSnack(context, 'Dat is geen getal boven nul.', isError: true);
        }
        return;
      }
      await update(write(value));
    }

    String shown(double? value, String unit) =>
        value == null ? 'Geen doel' : '${fieldNumber(value)} $unit';

    return Scaffold(
      appBar: AppBar(title: const Text('Voeding')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        children: [
          SwitchListTile(
            title: const Text('Voeding bijhouden'),
            subtitle: const Text(
              'Wat je eet, per maaltijd: kcal, eiwit, koolhydraten en vet. '
              'Uit is het nergens te zien; wat je al invulde, blijft '
              'bewaard.',
            ),
            value: settings.trackNutrition,
            onChanged: (value) =>
                update(AppSettingsTableCompanion(trackNutrition: Value(value))),
          ),
          if (settings.trackNutrition) ...[
            const SectionHeader('Doelen per dag'),
            ListTile(
              title: const Text('Energie'),
              subtitle: Text(shown(settings.targetKcal, 'kcal')),
              onTap: () => target(
                'Energie per dag (kcal)',
                'kcal',
                settings.targetKcal,
                (v) => AppSettingsTableCompanion(targetKcal: Value(v)),
              ),
            ),
            ListTile(
              title: const Text('Eiwit'),
              subtitle: Text(shown(settings.targetProtein, 'g')),
              onTap: () => target(
                'Eiwit per dag (g)',
                'g',
                settings.targetProtein,
                (v) => AppSettingsTableCompanion(targetProtein: Value(v)),
              ),
            ),
            ListTile(
              title: const Text('Koolhydraten'),
              subtitle: Text(shown(settings.targetCarbs, 'g')),
              onTap: () => target(
                'Koolhydraten per dag (g)',
                'g',
                settings.targetCarbs,
                (v) => AppSettingsTableCompanion(targetCarbs: Value(v)),
              ),
            ),
            ListTile(
              title: const Text('Vet'),
              subtitle: Text(shown(settings.targetFat, 'g')),
              onTap: () => target(
                'Vet per dag (g)',
                'g',
                settings.targetFat,
                (v) => AppSettingsTableCompanion(targetFat: Value(v)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(
                'Je doelen vul je zelf in. FitLog rekent er geen uit: een '
                'getal dat het niet kan weten, zou het verzinnen.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
