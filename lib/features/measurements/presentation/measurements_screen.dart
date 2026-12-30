import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/calendar.dart';
import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/day_picker.dart';
import '../../../core/widgets/fields.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/rows.dart';
import '../../prompts/data/moment_facts.dart';
import '../../prompts/domain/coach_moments.dart';
import '../../prompts/presentation/moment_answer_card.dart';
import '../../prompts/presentation/prompt_providers.dart';
import 'body_figure.dart';
import '../../../core/widgets/appear.dart';

part 'measurements_screen.g.dart';

@riverpod
Stream<Map<MeasurementType, BodyMeasurementRow>> latestMeasurements(Ref ref) =>
    ref.watch(databaseProvider).recordsDao.watchLatestMeasurements();

@riverpod
Stream<List<BodyMeasurementRow>> measurementHistory(
  Ref ref,
  MeasurementType type,
) => ref.watch(databaseProvider).recordsDao.watchMeasurements(type: type);

/// Your weight, your body fat, and every girth beside the part it is taken
/// of.
///
/// A measure you have opens its history; one you do not, the sheet to take
/// it. There is no list of twelve rows - ten of them saying there was no
/// measurement yet.
class MeasurementsScreen extends ConsumerWidget {
  const MeasurementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final latest = ref.watch(latestMeasurementsProvider).value ?? const {};
    final theme = Theme.of(context);
    final formatters = ref.watch(formattersProvider);
    final weighing = weighingSubject(
      latest[MeasurementType.weight],
      ref.watch(latestMomentAnswerProvider(CoachMoment.weighing)).value,
      DateTime.now(),
    );
    final fat = latest[MeasurementType.bodyFat];
    final girths = [
      for (final type in [..._leftSide, ..._rightSide]) ?latest[type],
    ]..sort((a, b) => b.measuredAt.compareTo(a.measuredAt));

    return Scaffold(
      appBar: AppBar(
        // Smaller before it is cut: with large text it does not fit.
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('Gewicht en maten'),
        ),
        actions: [
          IconButton(
            tooltip: 'Meting toevoegen',
            onPressed: () => showAddMeasurementSheet(context, ref),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: 32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _Weight(latest: latest[MeasurementType.weight]),
          Reveal(
            child: weighing != null
                ? MomentAnswerCard(
                    moment: CoachMoment.weighing,
                    subject: weighing,
                    askNow: true,
                    about: 'mijn gewicht',
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                  )
                : null,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: kPageInset),
            child: Divider(height: 1),
          ),
          LooseRow(
            title: MeasurementType.bodyFat.label,
            subtitle: fat == null ? null : _day(fat),
            value: fat == null
                ? 'Meten'
                : formatters.measurement(MeasurementType.bodyFat, fat.value),
            valueColor: fat == null ? AppColors.accentOf(context) : null,
            trailing: const RowArrow(),
            onTap: () => _open(
              context,
              ref,
              MeasurementType.bodyFat,
              measured: fat != null,
            ),
          ),
          SectionHeader(
            'Maten',
            note: girths.isEmpty ? null : _day(girths.first),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: AppCard(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: _BodyMap(latest: latest),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kPageInset,
              AppSpacing.md,
              kPageInset,
              0,
            ),
            child: Text(
              'Tik op een maat om ze te meten, of om het verloop te zien. '
              'Links en rechts zoals in een spiegel.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `vandaag`, or `3 december`, with the year when it is another one.
String _day(BodyMeasurementRow row) {
  final at = DateTime.fromMillisecondsSinceEpoch(row.measuredAt);
  final now = DateTime.now();
  final days = calendarDays(at, now);
  if (days == 0) return 'vandaag';
  if (days == 1) return 'gisteren';
  final words = Formatters.dayMonthWords(at);
  return at.year == now.year ? words : '$words ${at.year}';
}

/// What a tap on a measure does: its history when there is one, the sheet
/// to take it when there is not.
void _open(
  BuildContext context,
  WidgetRef ref,
  MeasurementType type, {
  required bool measured,
}) {
  if (measured) {
    showMeasurementHistory(context, ref, type);
  } else {
    showAddMeasurementSheet(context, ref, type: type);
  }
}

/// Your weight, as large as it matters on this screen, with the way it went.
class _Weight extends ConsumerWidget {
  const _Weight({required this.latest});

  final BodyMeasurementRow? latest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const type = MeasurementType.weight;
    final history =
        ref.watch(measurementHistoryProvider(type)).value ?? const [];
    final row = latest;
    if (row == null) {
      return LooseRow(
        title: type.label,
        value: 'Meten',
        valueColor: AppColors.accentOf(context),
        trailing: const RowArrow(),
        onTap: () => _open(context, ref, type, measured: false),
      );
    }
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => _open(context, ref, type, measured: true),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: _Course(type: type, latest: row, history: history, size: 44),
        ),
      ),
    );
  }
}

/// A measure and its course: when, how much, how that differs from the first
/// time, and the line in between.
class _Course extends ConsumerWidget {
  const _Course({
    required this.type,
    required this.latest,
    required this.history,
    this.size = 34,
  });

  final MeasurementType type;
  final BodyMeasurementRow latest;

  /// Newest first.
  final List<BodyMeasurementRow> history;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formatters = ref.watch(formattersProvider);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    DateTime at(BodyMeasurementRow row) =>
        DateTime.fromMillisecondsSinceEpoch(row.measuredAt);

    String? change() {
      if (history.length < 2) return null;
      final difference = history.first.value - history.last.value;
      final since = 'sinds ${Formatters.dayMonth(at(history.last))}';
      if (difference.abs() < 0.05) return 'gelijk $since';
      return '${difference > 0 ? '+' : ''}'
          '${formatters.measurement(type, difference)} $since';
    }

    // The words stand in from the edge; the line runs from one side to the
    // other.
    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: kPageInset),
      child: child,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        inset(Text('${type.label}, ${_day(latest)}', style: muted)),
        inset(
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                flex: 3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    formatters.measurement(type, latest.value),
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontSize: size,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -1,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              if (change() case final change?) ...[
                const SizedBox(width: AppSpacing.md),
                Flexible(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(change, textAlign: TextAlign.end, style: muted),
                  ),
                ),
              ],
            ],
          ),
        ),
        Reveal(
          child: history.length >= 2
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSpacing.md),
                    TrendLineChart(
                      height: 140,
                      edgeToEdge: true,
                      points: [
                        for (final row in history.reversed)
                          ChartPoint(
                            at(row),
                            formatters.toDisplayMeasurement(type, row.value),
                          ),
                      ],
                      valueLabel: formatters.decimal,
                    ),
                  ],
                )
              : null,
        ),
      ],
    );
  }
}

/// The girths on each side of the figure, top to bottom.
const _leftSide = [
  MeasurementType.neck,
  MeasurementType.leftArm,
  MeasurementType.waist,
  MeasurementType.leftThigh,
  MeasurementType.leftCalf,
];
const _rightSide = [
  MeasurementType.chest,
  MeasurementType.rightArm,
  MeasurementType.hips,
  MeasurementType.rightThigh,
  MeasurementType.rightCalf,
];

/// The figure, with the girths in even rows on either side of it, each about
/// as high as the part it is of. No lines from one to the other: the name
/// says it, and ten lines made a diagram of it.
///
/// The figure is as tall as the rows leave it: larger text makes all of it
/// larger instead of laying one label over the next.
class _BodyMap extends StatelessWidget {
  const _BodyMap({required this.latest});

  final Map<MeasurementType, BodyMeasurementRow> latest;

  @override
  Widget build(BuildContext context) {
    Widget side(List<MeasurementType> types, {required bool end}) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final type in types)
            _Girth(type: type, latest: latest[type], end: end),
        ],
      ),
    );
    return Stack(
      children: [
        Positioned.fill(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 250),
              child: FractionallySizedBox(
                heightFactor: 0.8,
                child: BodyFigure(color: AppColors.trackOf(context)),
              ),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            side(_leftSide, end: false),
            // Room for the figure, which stands behind.
            const SizedBox(width: 72),
            side(_rightSide, end: true),
          ],
        ),
      ],
    );
  }
}

/// One girth beside the figure: its name, and its latest or "Meten".
class _Girth extends ConsumerWidget {
  const _Girth({required this.type, required this.latest, required this.end});

  final MeasurementType type;
  final BodyMeasurementRow? latest;

  /// On the right of the figure, so against its right edge.
  final bool end;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formatters = ref.watch(formattersProvider);
    final row = latest;
    final value = row == null ? null : formatters.measurement(type, row.value);
    final alignment = end
        ? AlignmentDirectional.centerEnd
        : AlignmentDirectional.centerStart;
    // Smaller before it breaks: a value on two lines is not a value.
    Widget whole(Text text) =>
        FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: text);
    return Semantics(
      button: true,
      label: '${type.label}, ${value ?? 'nog niet gemeten'}',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => _open(context, ref, type, measured: row != null),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              whole(
                Text(
                  type.label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              whole(
                Text(
                  value ?? 'Meten',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: value == null
                        ? FontWeight.w600
                        : FontWeight.w500,
                    color: value == null ? AppColors.accentOf(context) : null,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One measure in full: the latest and how it changed, its line, every
/// time it was taken, and taking it again.
Future<void> showMeasurementHistory(
  BuildContext context,
  WidgetRef ref,
  MeasurementType type,
) async {
  final again = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => SingleChildScrollView(child: _History(type: type)),
  );
  if (again == true && context.mounted) {
    await showAddMeasurementSheet(context, ref, type: type);
  }
}

class _History extends ConsumerWidget {
  const _History({required this.type});

  final MeasurementType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final formatters = ref.watch(formattersProvider);
    final history =
        ref.watch(measurementHistoryProvider(type)).value ?? const [];

    return Padding(
      padding: EdgeInsets.only(
        bottom: AppSpacing.lg + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Swap(
            shown: history.isEmpty,
            child: history.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: kPageInset),
                    child: Text(
                      '${type.label}, nog niets gemeten',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : _Course(type: type, latest: history.first, history: history),
          ),
          const SizedBox(height: AppSpacing.md),
          RowList(
            children: [
              for (final row in history.take(12))
                LooseRow(
                  title: formatters.measurement(type, row.value),
                  subtitle: Formatters.date(
                    DateTime.fromMillisecondsSinceEpoch(row.measuredAt),
                  ),
                  trailing: IconButton(
                    tooltip: 'Verwijderen',
                    icon: const Icon(Icons.delete_outline, size: 20),
                    onPressed: () async {
                      final ok = await confirm(
                        context,
                        title: 'Meting verwijderen?',
                        message: 'Deze meting verdwijnt uit je grafiek.',
                        confirmLabel: 'Verwijderen',
                        destructive: true,
                      );
                      if (ok) {
                        await ref
                            .read(databaseProvider)
                            .recordsDao
                            .deleteMeasurement(row.id);
                      }
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Meting toevoegen'),
            ),
          ),
        ],
      ),
    );
  }
}

/// The bottom sheet that adds one measurement.
Future<void> showAddMeasurementSheet(
  BuildContext context,
  WidgetRef ref, {
  MeasurementType? type,
}) async {
  final formatters = ref.read(formattersProvider);
  var selected = type ?? MeasurementType.weight;
  var value = const KeypadValue.empty();
  var missing = false;
  var date = DateTime.now();
  final noteController = TextEditingController();

  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => RaisedFields(
      child: StatefulBuilder(
        builder: (context, setState) => Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            bottom:
                MediaQuery.viewInsetsOf(context).bottom +
                MediaQuery.paddingOf(context).bottom +
                AppSpacing.lg,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Meting toevoegen',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.lg),
                PickerField(
                  label: 'Type',
                  text: selected.label,
                  onTap: () async {
                    final picked = await pickMeasurementType(
                      context,
                      current: selected,
                      unitLabel: formatters.measurementUnitLabel,
                    );
                    if (picked == null || picked == selected) return;
                    // The value belongs to the old type - 82 kg does not become
                    // 82 cm because you changed your mind about what you were
                    // measuring.
                    setState(() {
                      selected = picked;
                      value = const KeypadValue.empty();
                    });
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                InkWell(
                  onTap: () async {
                    final result = await showKeypadSheet(
                      context: context,
                      kind: selected.unit == MeasurementUnit.kg
                          ? KeypadFieldKind.weight
                          : KeypadFieldKind.distance,
                      initialValue: value,
                      unitLabel: formatters.measurementUnitLabel(selected),
                      title: selected.label,
                      steps: selected.unit == MeasurementUnit.kg
                          ? const [0.1, 0.5, 1]
                          : const [0.5, 1],
                    );
                    if (result == null) return;
                    setState(() {
                      value = result;
                      missing = false;
                    });
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Waarde',
                      error: missing
                          ? const FieldError('Vul een waarde in')
                          : null,
                      suffixText: formatters.measurementUnitLabel(selected),
                    ),
                    child: Text(
                      value.isEmpty ? 'Tik om in te vullen' : value.text,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                InkWell(
                  onTap: () async {
                    final picked = await showDayPicker(
                      context,
                      title: 'Wanneer mat je dit?',
                      chosen: date,
                      first: DateTime(2000),
                      last: DateTime.now(),
                    );
                    if (picked != null) setState(() => date = picked);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Datum'),
                    child: Text(Formatters.date(date)),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: noteController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Notitie'),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: () async {
                    final number = value.number;
                    if (number == null) {
                      setState(() => missing = true);
                      return;
                    }
                    await ref
                        .read(databaseProvider)
                        .recordsDao
                        .addMeasurement(
                          type: selected,
                          value: formatters.fromDisplayMeasurement(
                            selected,
                            number,
                          ),
                          measuredAt: date,
                          note: noteController.text.trim().isEmpty
                              ? null
                              : noteController.text.trim(),
                        );
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: const Text('Opslaan'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  noteController.dispose();
}

/// What the coach on Gewicht en maten is about: what it said last while that
/// is less than a week ago, the newest weighing after that.
String? weighingSubject(
  BodyMeasurementRow? newest,
  MomentAnswerRow? last,
  DateTime now,
) {
  if (last != null &&
      now.difference(DateTime.fromMillisecondsSinceEpoch(last.createdAt)) <
          kWeighingEvery) {
    return last.subject;
  }
  if (newest == null) return last?.subject;
  return MomentSubject.day(
    DateTime.fromMillisecondsSinceEpoch(newest.measuredAt),
  );
}
