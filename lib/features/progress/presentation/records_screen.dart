import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/exercise_avatar.dart';
import '../../../core/widgets/number_columns.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settled.dart';
import '../../../routing/routes.dart';
import '../../../core/widgets/set_columns.dart';
import 'progress_providers.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/theme/app_motion.dart';

enum _Sort {
  recent('Nieuwste eerst'),
  exercise('Op oefening'),
  value('Hoogste waarde');

  const _Sort(this.label);

  final String label;
}

/// Every personal record: an exercise a row, or one kind of them.
class RecordsScreen extends ConsumerStatefulWidget {
  const RecordsScreen({super.key});

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen> {
  PrType? _type;
  _Sort _sort = _Sort.recent;

  @override
  Widget build(BuildContext context) {
    final formatters = ref.watch(formattersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Records'),
        actions: [
          PopupMenuButton<_Sort>(
            popUpAnimationStyle: AppMotion.popup,
            tooltip: 'Volgorde',
            icon: const Icon(Icons.sort),
            onSelected: (value) => setState(() => _sort = value),
            itemBuilder: (context) => [
              for (final sort in _Sort.values)
                checkedItem(
                  context,
                  value: sort,
                  label: sort.label,
                  checked: sort == _sort,
                ),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              children: [
                FilterChip(
                  label: const Text('Alle'),
                  selected: _type == null,
                  onSelected: (_) => setState(() => _type = null),
                ),
                const SizedBox(width: AppSpacing.sm),
                for (final type in PrType.values) ...[
                  FilterChip(
                    label: Text(type.label),
                    selected: _type == type,
                    onSelected: (_) => setState(() => _type = type),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
              ],
            ),
          ),
        ),
      ),
      body: Settled<PrType?>(
        wanted: _type,
        needs: (ref, type) => [ref.watch(allRecordsProvider(type: type))],
        builder: (context, ref, type) => Arriving(
          child: ref
              .watch(allRecordsProvider(type: type))
              .when(
                loading: () => const PageLoading(),
                error: (error, _) => ErrorState(
                  error: error,
                  onRetry: () => ref.invalidate(allRecordsProvider),
                ),
                data: (list) {
                  if (list.isEmpty) {
                    return EmptyState(
                      icon: Icons.emoji_events_outlined,
                      title: 'Nog geen records',
                      message:
                          'Elke afgevinkte set telt mee. Je eerste workout levert '
                          'meteen records op.',
                      actionLabel: 'Naar routines',
                      onAction: () => context.go(Routes.train),
                    );
                  }

                  final sorted = type == null ? list : _sorted(list);
                  return CustomScrollView(
                    slivers: [
                      if (type == null)
                        ..._perExercise(list, formatters)
                      else ...[
                        const SliverToBoxAdapter(
                          child: SizedBox(height: AppSpacing.md),
                        ),
                        _InCard(
                          count: list.length,
                          row: (index) => _one(sorted[index], formatters),
                        ),
                      ],
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height:
                              AppSpacing.lg +
                              MediaQuery.paddingOf(context).bottom,
                        ),
                      ),
                    ],
                  );
                },
              ),
        ),
      ),
    );
  }

  /// Every exercise once, with its records beside each other. Those without a
  /// weight stand apart: they share no number with the others but the reps.
  List<Widget> _perExercise(
    List<RecordWithExercise> list,
    Formatters formatters,
  ) {
    final found = <String, _ExerciseRecords>{};
    for (final record in list) {
      found
          .putIfAbsent(
            record.exercise.id,
            () => _ExerciseRecords(record.exercise),
          )
          .add(record);
    }
    final all = found.values.toList();
    final groups = [
      ('Met gewicht', all.where((e) => e.hasWeight).toList()),
      ('Zonder gewicht', all.where((e) => !e.hasWeight).toList()),
    ];
    return [
      for (final (title, exercises) in groups)
        if (exercises.isNotEmpty) ...[
          SliverToBoxAdapter(child: SectionHeader(title)),
          ..._group(exercises, formatters),
        ],
    ];
  }

  List<Widget> _group(List<_ExerciseRecords> exercises, Formatters formatters) {
    // Only what somebody has: an empty column says nothing.
    final kinds = [
      for (final kind in PrType.values)
        if (exercises.any((e) => e.records.containsKey(kind))) kind,
    ];
    exercises.sort(switch (_sort) {
      _Sort.recent => (a, b) => b.newest.compareTo(a.newest),
      _Sort.exercise => (a, b) => a.name.compareTo(b.name),
      // By the first column, and by the next where that one is empty.
      _Sort.value => (a, b) {
        for (final kind in kinds) {
          final order = (b.records[kind] ?? -1).compareTo(
            a.records[kind] ?? -1,
          );
          if (order != 0) return order;
        }
        return 0;
      },
    });
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: ColumnNames([
            for (final kind in kinds) _column(kind, formatters),
          ]),
        ),
      ),
      _InCard(
        count: exercises.length,
        row: (index) => _all(exercises[index], kinds, formatters),
      ),
    ];
  }

  Widget _all(
    _ExerciseRecords exercise,
    List<PrType> kinds,
    Formatters formatters,
  ) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => context.push(Routes.exerciseDetail(exercise.exercise.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                0,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      exercise.exercise.name,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Text(
                    _day(exercise.newest),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            ColumnNumbers(
              [
                for (final kind in kinds)
                  switch (exercise.records[kind]) {
                    final value? => _number(kind, value, formatters),
                    null => '-',
                  },
              ],
              said: [
                for (final kind in kinds)
                  if (exercise.records[kind] case final value?)
                    '${kind.label} ${_value(kind, value, formatters)}',
              ].join(', '),
            ),
          ],
        ),
      ),
    );
  }

  /// The records of one kind, in the order that was asked for.
  List<RecordWithExercise> _sorted(List<RecordWithExercise> list) =>
      [...list]..sort(switch (_sort) {
        _Sort.recent => (a, b) => b.record.achievedAt.compareTo(
          a.record.achievedAt,
        ),
        _Sort.exercise => (a, b) => a.exercise.name.toLowerCase().compareTo(
          b.exercise.name.toLowerCase(),
        ),
        _Sort.value => (a, b) => b.record.value.compareTo(a.record.value),
      });

  Widget _one(RecordWithExercise record, Formatters formatters) => LooseRow(
    inset: AppSpacing.lg,
    leading: ExerciseAvatar(exercise: record.exercise, size: 36),
    title: record.exercise.name,
    subtitle: _day(record.record.achievedAt),
    value: _value(record.type, record.record.value, formatters),
    onTap: () => context.push(Routes.exerciseDetail(record.exercise.id)),
  );

  /// The year only when it is not this one.
  static String _day(int achievedAt) {
    final at = DateTime.fromMillisecondsSinceEpoch(achievedAt);
    return at.year == DateTime.now().year
        ? Formatters.dayMonth(at)
        : Formatters.date(at);
  }

  static String _column(PrType kind, Formatters formatters) => switch (kind) {
    PrType.maxWeight => columnLabel(KeypadFieldKind.weight, formatters),
    PrType.est1rm => '1RM',
    PrType.maxSetVolume => 'Volume',
    PrType.maxReps => columnLabel(KeypadFieldKind.reps, formatters),
    PrType.maxDuration => columnLabel(KeypadFieldKind.duration, formatters),
    PrType.maxDistance => columnLabel(KeypadFieldKind.distance, formatters),
  };

  /// [value] under [_column], which says the unit.
  static String _number(PrType kind, double value, Formatters formatters) =>
      switch (kind) {
        PrType.maxWeight => formatters.weightValue(value),
        PrType.est1rm => '${formatters.estimateValue(value)}',
        PrType.maxSetVolume => formatters.volumeValue(value),
        PrType.maxReps => '${value.round()}',
        PrType.maxDuration => Formatters.duration(value.round()),
        PrType.maxDistance => formatters.distanceValue(value),
      };

  static String _value(PrType kind, double value, Formatters formatters) =>
      switch (kind) {
        PrType.maxReps => '${value.round()}',
        PrType.maxSetVolume => formatters.volume(value),
        PrType.maxWeight => formatters.weight(value),
        PrType.est1rm => formatters.estimate(value),
        PrType.maxDuration => Formatters.duration(value.round()),
        PrType.maxDistance => formatters.distance(value),
      };
}

/// The records of one exercise.
class _ExerciseRecords {
  _ExerciseRecords(this.exercise);

  final ExerciseRow exercise;
  final Map<PrType, double> records = {};

  /// When the last of them was set.
  int newest = 0;

  String get name => exercise.name.toLowerCase();

  bool get hasWeight =>
      records.containsKey(PrType.maxWeight) ||
      records.containsKey(PrType.est1rm) ||
      records.containsKey(PrType.maxSetVolume);

  void add(RecordWithExercise found) {
    records[found.type] = found.record.value;
    newest = math.max(newest, found.record.achievedAt);
  }
}

/// Rows in one card, built as they come into sight.
class _InCard extends StatelessWidget {
  const _InCard({required this.count, required this.row});

  final int count;
  final Widget Function(int index) row;

  @override
  Widget build(BuildContext context) {
    const corner = Radius.circular(AppSpacing.radiusLg);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      sliver: DecoratedSliver(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.all(corner),
          boxShadow: AppColors.cardShadowOf(context),
        ),
        sliver: SliverList.separated(
          itemCount: count,
          separatorBuilder: (_, _) => const Divider(height: 1),
          // The touch of a row stays inside the round corners.
          itemBuilder: (_, index) => Material(
            type: MaterialType.transparency,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.vertical(
              top: index == 0 ? corner : Radius.zero,
              bottom: index == count - 1 ? corner : Radius.zero,
            ),
            child: row(index),
          ),
        ),
      ),
    );
  }
}
