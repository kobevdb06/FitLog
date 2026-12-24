import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/deload.dart';
import '../../../core/db/database.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settings_list.dart';
import 'deload_start_sheet.dart';
import '../../../core/widgets/appear.dart';

/// Instellingen → Training → Deload: everything a deload does, and when the
/// app proposes one.
class DeloadSettingsScreen extends ConsumerWidget {
  const DeloadSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    Future<void> update(AppSettingsTableCompanion change) =>
        ref.read(databaseProvider).settingsDao.updateSettings(change);

    return Scaffold(
      appBar: AppBar(title: const Text('Deload')),
      body: Arriving(
        child: settings == null
            ? const PageLoading()
            : SettingsList(
                children: [
                  SettingsNote(
                    'Een lichtere week om te herstellen. Wat hier staat, stelt '
                    'het startblad voor; daar pas je het aan voor één keer.',
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      0,
                    ),
                    child: OutlinedButton(
                      onPressed: () =>
                          showDeloadStartSheet(context, source: 'user'),
                      child: const Text('Deload plannen'),
                    ),
                  ),
                  const SectionHeader('Hoe licht'),
                  Container(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.lg,
                      AppSpacing.lg,
                      AppSpacing.sm,
                    ),
                    child: Column(
                      children: [
                        DeloadPercentSlider(
                          label: 'Minder werksets',
                          value: settings.deloadSetsPercent,
                          range: kDeloadSets,
                          onChanged: (v) => update(
                            AppSettingsTableCompanion(
                              deloadSetsPercent: Value(v),
                            ),
                          ),
                        ),
                        DeloadPercentSlider(
                          label: 'Lichter gewicht',
                          value: settings.deloadWeightPercent,
                          range: kDeloadWeight,
                          onChanged: (v) => update(
                            AppSettingsTableCompanion(
                              deloadWeightPercent: Value(v),
                            ),
                          ),
                        ),
                        DeloadPercentSlider(
                          label: 'Minder herhalingen',
                          value: settings.deloadRepsPercent,
                          range: kDeloadReps,
                          onChanged: (v) => update(
                            AppSettingsTableCompanion(
                              deloadRepsPercent: Value(v),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  SwitchListTile(
                    title: const Text('Dropsets en sets tot falen weglaten'),
                    subtitle: const Text(
                      'In een deload ga je niet tot het uiterste.',
                    ),
                    value: settings.deloadDropHardSets,
                    onChanged: (v) => update(
                      AppSettingsTableCompanion(deloadDropHardSets: Value(v)),
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Recordpogingen toestaan'),
                    subtitle: const Text('Tijdens een deload.'),
                    value: settings.deloadPrAttempts,
                    onChanged: (v) => update(
                      AppSettingsTableCompanion(deloadPrAttempts: Value(v)),
                    ),
                  ),
                  const SectionHeader('Standaard starten'),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.sm,
                    ),
                    child: ChoiceBar<String>(
                      values: const ['today', 'monday'],
                      label: (v) => v == 'today' ? 'Vandaag' : 'Maandag',
                      selected: settings.deloadStart,
                      onChanged: (v) => update(
                        AppSettingsTableCompanion(deloadStart: Value(v)),
                      ),
                    ),
                  ),
                  PickRow<int>(
                    title: 'Standaardduur',
                    selected: settings.deloadDays,
                    values: [
                      for (var v = kDeloadMinDays; v <= kDeloadMaxDays; v++) v,
                    ],
                    label: (v) => '$v ${v == 1 ? 'dag' : 'dagen'}',
                    onChanged: (v) =>
                        update(AppSettingsTableCompanion(deloadDays: Value(v))),
                  ),
                  const SectionHeader('Voorstellen'),
                  SwitchListTile(
                    title: const Text('Deload voorstellen'),
                    subtitle: Text(
                      settings.deloadSuggest
                          ? 'Een kaart op Start als het tijd is.'
                          : 'Uit. Er komen geen voorstellen tot je dit weer '
                                'aanzet.',
                    ),
                    value: settings.deloadSuggest,
                    onChanged: (v) => update(
                      AppSettingsTableCompanion(
                        deloadSuggest: Value(v),
                        // Switched on again: not still put away by Later.
                        deloadSnoozedUntil: v
                            ? const Value(null)
                            : const Value.absent(),
                      ),
                    ),
                  ),
                  PickRow<int>(
                    title: 'Na zoveel weken zonder pauze',
                    selected: settings.deloadSuggestWeeks,
                    values: [for (var v = 2; v <= 16; v++) v],
                    label: (v) => '$v weken',
                    onChanged: !settings.deloadSuggest
                        ? null
                        : (v) => update(
                            AppSettingsTableCompanion(
                              deloadSuggestWeeks: Value(v),
                            ),
                          ),
                  ),
                  PickRow<int>(
                    title: 'Of als zoveel oefeningen stilstaan',
                    selected: settings.deloadSuggestStalled,
                    values: [for (var v = 1; v <= 10; v++) v],
                    label: (v) => '$v',
                    onChanged: !settings.deloadSuggest
                        ? null
                        : (v) => update(
                            AppSettingsTableCompanion(
                              deloadSuggestStalled: Value(v),
                            ),
                          ),
                  ),
                  PickRow<int>(
                    title: 'Later vraagt opnieuw na',
                    selected: settings.deloadLaterDays,
                    values: [for (var v = 1; v <= 14; v++) v],
                    label: (v) => '$v ${v == 1 ? 'dag' : 'dagen'}',
                    onChanged: !settings.deloadSuggest
                        ? null
                        : (v) => update(
                            AppSettingsTableCompanion(
                              deloadLaterDays: Value(v),
                            ),
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}
