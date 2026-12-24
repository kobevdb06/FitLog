import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/db/models.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/exercise_avatar.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settled.dart';
import '../../../routing/routes.dart';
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

/// Every personal record, grouped per exercise.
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
                PopupMenuItem(value: sort, child: Text(sort.label)),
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

                  final sorted = [...list];
                  switch (_sort) {
                    case _Sort.recent:
                      sorted.sort(
                        (a, b) =>
                            b.record.achievedAt.compareTo(a.record.achievedAt),
                      );
                    case _Sort.exercise:
                      sorted.sort(
                        (a, b) => a.exercise.name.toLowerCase().compareTo(
                          b.exercise.name.toLowerCase(),
                        ),
                      );
                    case _Sort.value:
                      // Kind by kind: 5000 metres is not more than 100 kilos
                      // (DECISIONS 368).
                      sorted.sort((a, b) {
                        final kind = a.type.index.compareTo(b.type.index);
                        return kind != 0
                            ? kind
                            : b.record.value.compareTo(a.record.value);
                      });
                  }

                  // With the kinds under each other, each under its name.
                  final rows = <Object>[
                    for (final (index, record) in sorted.indexed) ...[
                      if (_sort == _Sort.value &&
                          type == null &&
                          (index == 0 || sorted[index - 1].type != record.type))
                        record.type,
                      record,
                    ],
                  ];

                  return ListView.builder(
                    padding: EdgeInsets.only(
                      top: AppSpacing.sm,
                      bottom:
                          AppSpacing.sm + MediaQuery.paddingOf(context).bottom,
                    ),
                    itemCount: rows.length,
                    itemBuilder: (context, index) {
                      final row = rows[index];
                      if (row is PrType) return SectionHeader(row.label);
                      final record = row as RecordWithExercise;
                      return ListTile(
                        onTap: () => context.push(
                          Routes.exerciseDetail(record.exercise.id),
                        ),
                        leading: ExerciseAvatar(
                          exercise: record.exercise,
                          size: 36,
                        ),
                        title: Text(record.exercise.name),
                        subtitle: Text(
                          '${record.type.label}, '
                          '${_day(DateTime.fromMillisecondsSinceEpoch(record.record.achievedAt))}',
                        ),
                        trailing: Text(
                          _value(record, formatters),
                          style: rowValueStyle(context),
                        ),
                      );
                    },
                  );
                },
              ),
        ),
      ),
    );
  }

  /// The year only when it is not this one.
  static String _day(DateTime at) => at.year == DateTime.now().year
      ? Formatters.dayMonth(at)
      : Formatters.date(at);

  String _value(RecordWithExercise record, Formatters formatters) {
    switch (record.type) {
      case PrType.maxReps:
        return '${record.record.value.round()}';
      case PrType.maxSetVolume:
        return formatters.volume(record.record.value);
      case PrType.maxWeight:
        return formatters.weight(record.record.value);
      case PrType.est1rm:
        return formatters.estimate(record.record.value);
      case PrType.maxDuration:
        return Formatters.duration(record.record.value.round());
      case PrType.maxDistance:
        return formatters.distance(record.record.value);
    }
  }
}
