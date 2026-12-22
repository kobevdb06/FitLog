import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/plates.dart';
import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settings_list.dart';
import '../../../routing/routes.dart';
import 'settings_tiles.dart';

/// How a session goes: rest, warm-ups, what is logged and hinted, PR
/// attempts, and the bar and plates in your gym.
class TrainingSettingsScreen extends ConsumerWidget {
  const TrainingSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    final formatters = ref.watch(formattersProvider);

    if (settings == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    Future<void> update(AppSettingsTableCompanion changes) =>
        ref.read(databaseProvider).settingsDao.updateSettings(changes);

    return Scaffold(
      appBar: AppBar(title: const Text('Training')),
      body: SettingsList(
        children: [
          const SectionHeader('Rusttimer'),
          const NotificationsOffBanner(),
          PickRow<int>(
            title: 'Standaard rusttijd',
            subtitle: 'Tussen twee sets',
            values: {
              ...const [30, 60, 90, 120, 180, 240],
              settings.defaultRestSeconds,
            }.toList()..sort(),
            label: (v) => v == 0 ? 'Geen rust' : '$v sec',
            selected: settings.defaultRestSeconds,
            onChanged: (v) =>
                update(AppSettingsTableCompanion(defaultRestSeconds: Value(v))),
            other: 'Andere tijd',
            onOther: () async {
              final result = await showKeypadSheet(
                context: context,
                kind: KeypadFieldKind.duration,
                initialValue: KeypadValue.fromNumber(
                  settings.defaultRestSeconds,
                  decimals: 0,
                ),
                unitLabel: 'sec',
                title: 'Standaard rusttijd',
              );
              final seconds = result?.intValue;
              if (seconds == null) return;
              await update(
                AppSettingsTableCompanion(defaultRestSeconds: Value(seconds)),
              );
            },
          ),
          const SectionHeader('Tijdens een training'),
          PickRow<int>(
            title: 'Warming-up sets',
            subtitle: 'Bij een nieuwe oefening',
            values: const [0, 1, 2, 3, 4, 5],
            label: (v) => v == 0 ? 'Geen' : Formatters.amount(v, 'set', 'sets'),
            selected: settings.defaultWarmupSets,
            onChanged: (value) => update(
              AppSettingsTableCompanion(defaultWarmupSets: Value(value)),
            ),
          ),
          SwitchListTile(
            title: const Text('RPE bijhouden'),
            subtitle: const Text(
              'Een extra kolom: hoe zwaar een set aanvoelde, van 1 tot 10',
            ),
            value: settings.trackRpe,
            onChanged: (value) =>
                update(AppSettingsTableCompanion(trackRpe: Value(value))),
          ),
          SwitchListTile(
            title: const Text('Hint per oefening'),
            subtitle: const Text(
              'Wat je vandaag probeert, op basis van je vorige keer',
            ),
            value: settings.progressionHints,
            onChanged: (value) => update(
              AppSettingsTableCompanion(progressionHints: Value(value)),
            ),
          ),
          ListTile(
            title: const Text('Deload'),
            subtitle: const Text(
              'Hoeveel lichter, hoe lang, en wanneer FitLog er een voorstelt',
            ),
            trailing: const RowArrow(),
            onTap: () => context.push(Routes.settingsDeload),
          ),
          const SectionHeader('PR-pogingen'),
          PickRow<int>(
            title: 'Opwarmsets in de ladder',
            subtitle: 'Tussen 40% en 90% van je doel',
            values: const [2, 4, 6, 8],
            label: (v) => '$v sets',
            selected: const [2, 4, 6, 8].contains(settings.prDefaultWarmupSets)
                ? settings.prDefaultWarmupSets
                : 4,
            onChanged: (value) => update(
              AppSettingsTableCompanion(prDefaultWarmupSets: Value(value)),
            ),
          ),
          PickRow<int>(
            title: 'Extra pogingen bij succes',
            subtitle: 'Aanbod na een geslaagde poging',
            values: const [0, 1, 2, 3],
            label: (v) => v == 0 ? 'Geen' : '$v',
            selected: settings.prDefaultExtraAttempts.clamp(0, 3),
            onChanged: (value) => update(
              AppSettingsTableCompanion(prDefaultExtraAttempts: Value(value)),
            ),
          ),
          const SectionHeader('Stang en schijven'),
          PickRow<double>(
            title: 'Gewicht van de stang',
            subtitle: 'Voor de schijvenberekening',
            values: _bars(formatters, settings.barWeightKg),
            label: formatters.weight,
            selected: _bars(
              formatters,
              settings.barWeightKg,
            ).firstWhere((b) => samePlate(b, settings.barWeightKg)),
            onChanged: (v) =>
                update(AppSettingsTableCompanion(barWeightKg: Value(v))),
            other: 'Ander gewicht',
            onOther: () async {
              final result = await showKeypadSheet(
                context: context,
                kind: KeypadFieldKind.weight,
                initialValue: KeypadValue.fromNumber(
                  formatters.toDisplayWeight(settings.barWeightKg),
                ),
                unitLabel: formatters.weightUnitLabel,
                title: 'Gewicht van de stang',
              );
              final value = result?.number;
              if (value == null) return;
              await update(
                AppSettingsTableCompanion(
                  barWeightKg: Value(formatters.fromDisplayWeight(value)),
                ),
              );
            },
          ),
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: _PlateEditor(
              plates: decodePlates(settings.availablePlatesKg),
              formatters: formatters,
              onChanged: (plates) => update(
                AppSettingsTableCompanion(
                  availablePlatesKg: Value(encodePlates(plates)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The bars most gyms have, lightest first, and yours.
List<double> _bars(Formatters formatters, double own) {
  final usual = formatters.weightUnit == WeightUnit.lb
      ? [
          for (final lb in const [15.0, 35.0, 45.0])
            formatters.fromDisplayWeight(lb),
        ]
      : const [7.0, 10.0, 15.0, 20.0];
  return [...usual, if (!usual.any((b) => samePlate(b, own))) own]..sort();
}

/// The plates in your gym: the standard set for your unit, and any of your
/// own on top - microplates, a 0.5 kg disc, kilo plates in a pound gym.
class _PlateEditor extends StatelessWidget {
  const _PlateEditor({
    required this.plates,
    required this.formatters,
    required this.onChanged,
  });

  /// Kilograms, as stored.
  final List<double> plates;
  final Formatters formatters;
  final ValueChanged<List<double>> onChanged;

  bool get _pounds => formatters.weightUnit == WeightUnit.lb;

  bool _has(double plate) => plates.any((p) => samePlate(p, plate));

  /// Leaves at least one plate: a bar with nothing to load is no setting.
  void _without(double plate) {
    final next = [
      for (final p in plates)
        if (!samePlate(p, plate)) p,
    ];
    if (next.isNotEmpty) onChanged(next);
  }

  Future<void> _add(BuildContext context) async {
    final result = await showKeypadSheet(
      context: context,
      kind: KeypadFieldKind.weight,
      initialValue: const KeypadValue.empty(),
      unitLabel: formatters.weightUnitLabel,
      title: 'Schijf toevoegen',
    );
    final value = result?.number;
    if (value == null || value <= 0) return;
    final plate = formatters.fromDisplayWeight(value);
    if (_has(plate)) return;
    onChanged([...plates, plate]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final standard = standardPlatesKg(pounds: _pounds);
    final own = [
      for (final p in plates)
        if (!standard.any((s) => samePlate(s, p))) p,
    ]..sort((a, b) => b.compareTo(a));
    final isStandard =
        own.isEmpty && standard.every(_has) && plates.length == standard.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Beschikbare schijven per zijde',
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final plate in standard)
              FilterChip(
                label: Text(formatters.weight(plate)),
                selected: _has(plate),
                onSelected: (selected) =>
                    selected ? onChanged([...plates, plate]) : _without(plate),
              ),
            // Your own: always there, until you take them away.
            for (final plate in own)
              InputChip(
                label: Text(formatters.weight(plate)),
                selected: true,
                onSelected: (_) {},
                deleteButtonTooltipMessage: 'Weghalen',
                onDeleted: () => _without(plate),
              ),
            ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('Schijf toevoegen'),
              onPressed: () => _add(context),
            ),
          ],
        ),
        if (!isStandard)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: TextButton(
              onPressed: () => onChanged(standard),
              child: Text(
                'Standaardset in ${_pounds ? 'lb' : 'kg'} terugzetten',
              ),
            ),
          ),
      ],
    );
  }
}
