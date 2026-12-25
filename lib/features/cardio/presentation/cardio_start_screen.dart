import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/calc/cardio.dart';
import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/keypad_sheet.dart';
import '../../../core/widgets/keypad_value.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settings_list.dart';
import '../../../core/widgets/step_page.dart';
import '../../../routing/routes.dart';
import '../domain/cardio_text.dart';
import 'cardio_icons.dart';
import 'cardio_providers.dart';
import 'cardio_start.dart';

/// Asks for a new amount of [value]; null when the keypad is put away, and an
/// empty one when the field was cleared.
Future<KeypadValue?> askCardioAmount(
  BuildContext context,
  CardioValueRow value,
  double? amount,
) => showKeypadSheet(
  context: context,
  kind: switch (value.what) {
    CardioRole.kcal || CardioRole.heartRate => KeypadFieldKind.reps,
    _ => KeypadFieldKind.distance,
  },
  title: value.name,
  unitLabel: value.unit.isEmpty ? null : value.unit,
  initialValue: KeypadValue.fromNumber(amount),
  steps: switch (value.what) {
    CardioRole.speed || CardioRole.distance => const [0.1, 0.5, 1],
    CardioRole.incline => const [0.5, 1],
    CardioRole.kcal => const [10, 50],
    _ => const [1, 5],
  },
);

/// A number to tap and type over.
class CardioField extends StatelessWidget {
  const CardioField({
    super.key,
    required this.text,
    required this.said,
    required this.onTap,
    this.width = 76,
  });

  final String text;
  final String said;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$said, $text',
    excludeSemantics: true,
    child: Material(
      color: AppColors.slotOf(context),
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minWidth: width, minHeight: 44),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          alignment: Alignment.center,
          child: Text(
            text,
            style: rowValueStyle(context)
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ),
    ),
  );
}

/// Before a session: what you aim at, and how you begin.
class CardioStartScreen extends ConsumerStatefulWidget {
  const CardioStartScreen({super.key, required this.machineId});

  final String machineId;

  @override
  ConsumerState<CardioStartScreen> createState() => _CardioStartScreenState();
}

class _CardioStartScreenState extends ConsumerState<CardioStartScreen> {
  bool _ready = false;
  CardioGoal? _goal;
  double _minutes = 30;
  double _km = 5;
  final Map<String, double> _starts = {};

  void _fill(CardioMachine machine, CardioDetail? last) {
    if (_ready) return;
    _ready = true;
    _starts.addAll(startsOf(machine, last));
    _goal = last?.goal;
    final amount = last?.row.goalAmount;
    if (amount == null) return;
    if (_goal == CardioGoal.time) _minutes = amount;
    if (_goal == CardioGoal.distance) _km = amount;
  }

  Future<void> _typeGoal() async {
    final distance = _goal == CardioGoal.distance;
    final typed = await showKeypadSheet(
      context: context,
      kind: distance ? KeypadFieldKind.distance : KeypadFieldKind.reps,
      title: 'Doel',
      unitLabel: distance ? 'km' : 'min',
      initialValue: KeypadValue.fromNumber(distance ? _km : _minutes),
      steps: distance ? null : const [1, 5, 10],
    );
    final amount = typed?.number;
    if (amount == null || amount <= 0 || !mounted) return;
    setState(() => distance ? _km = amount : _minutes = amount);
  }

  @override
  Widget build(BuildContext context) {
    final machine = ref.watch(cardioMachineProvider(widget.machineId)).value;
    final sessions = ref.watch(machineSessionsProvider(widget.machineId)).value;
    if (machine == null || sessions == null) {
      return Scaffold(appBar: AppBar(), body: const PageLoading());
    }
    final last = sessions.firstOrNull;
    _fill(machine, last);

    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final now = DateTime.now();
    final speedValue = machine.during
        .where((v) => v.what == CardioRole.speed)
        .firstOrNull;
    final speed = _starts[speedValue?.id];
    // Without a speed there is no saying how far you are.
    final goals = [
      null,
      CardioGoal.time,
      if (speedValue != null) CardioGoal.distance,
    ];
    final goal = goals.contains(_goal) ? _goal : null;
    final needs = cardioTimeFor(_km, speed);

    return Scaffold(
      appBar: AppBar(
        title: Text(machine.name),
        actions: [
          IconButton(
            tooltip: 'Aanpassen',
            onPressed: () => context.push(Routes.cardioMachineEdit(machine.id)),
            icon: const Icon(Icons.edit_outlined),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        children: [
          if (last != null)
            LooseRow(
              title:
                  '${Formatters.capitalised(cardioDay(last.startedAt, now))} '
                  '${cardioInShort(last, kcal: true)}',
              titleStyle: muted,
              trailing: const RowArrow(),
              tooltip: 'Vooruitgang en eerdere keren',
              onTap: () => context.push(Routes.cardioMachine(machine.id)),
            ),
          const SectionHeader('Doel'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: ChoiceBar<CardioGoal?>(
              values: goals,
              selected: goal,
              label: (goal) => switch (goal) {
                null => 'Vrij',
                CardioGoal.time => 'Tijd',
                CardioGoal.distance => 'Afstand',
              },
              onChanged: (picked) => setState(() => _goal = picked),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 112),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                kPageInset,
                AppSpacing.md,
                kPageInset,
                0,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (goal == null)
                    Text(
                      'Geen doel. De tijd loopt tot je zelf stopt.',
                      style: muted,
                      textAlign: TextAlign.center,
                    )
                  else ...[
                    _GoalStepper(
                      amount: goal == CardioGoal.time
                          ? Formatters.number(_minutes)
                          : _km
                                .toStringAsFixed(
                                  (_km * 10).roundToDouble() == _km * 10
                                      ? 1
                                      : 2,
                                )
                                .replaceAll('.', ','),
                      unit: goal == CardioGoal.time ? 'min' : 'km',
                      less: goal == CardioGoal.time
                          ? '5 minuten minder'
                          : 'Halve kilometer minder',
                      more: goal == CardioGoal.time
                          ? '5 minuten meer'
                          : 'Halve kilometer meer',
                      onType: _typeGoal,
                      onStep: (by) => setState(() {
                        if (goal == CardioGoal.time) {
                          _minutes = (_minutes + by * 5).clamp(5, 600);
                        } else {
                          _km = (_km + by * 0.5).clamp(0.5, 500);
                        }
                      }),
                    ),
                    if (goal == CardioGoal.distance)
                      Text(
                        needs == null
                            ? 'Vul hieronder je snelheid in.'
                            : 'Ongeveer ${Formatters.durationWords(needs.inSeconds)} '
                                  'op ${Formatters.number(speed!)} '
                                  '${speedValue!.unit}',
                        style: muted,
                        textAlign: TextAlign.center,
                      ),
                  ],
                ],
              ),
            ),
          ),
          if (machine.during.isNotEmpty) ...[
            SectionHeader(
              'Zo begin je',
              note: last == null || startsOf(machine, last).isEmpty
                  ? null
                  : 'Zoals ${cardioDay(last.startedAt, now)}',
            ),
            SettingsCard(
              children: [
                for (final value in machine.during)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      kCardInset,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        CardioIcon(value.icon),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(child: CardioName(value)),
                        const SizedBox(width: AppSpacing.sm),
                        CardioField(
                          text: cardioAmount(_starts[value.id], value.what),
                          said: value.name,
                          onTap: () async {
                            final typed = await askCardioAmount(
                              context,
                              value,
                              _starts[value.id],
                            );
                            if (typed == null || !mounted) return;
                            setState(() {
                              if (typed.number case final amount?) {
                                _starts[value.id] = amount;
                              } else {
                                _starts.remove(value.id);
                              }
                            });
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
      bottomNavigationBar: BottomButtons(
        children: [
          FilledButton.icon(
            onPressed: goal == CardioGoal.distance && needs == null
                ? null
                : () => unawaited(
                    startCardio(
                      context,
                      ref,
                      machineId: machine.id,
                      goal: goal,
                      goalAmount: switch (goal) {
                        null => null,
                        CardioGoal.time => _minutes,
                        CardioGoal.distance => _km,
                      },
                      starts: {
                        for (final value in machine.during)
                          value.id: ?_starts[value.id],
                      },
                      replace: true,
                    ),
                  ),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Start'),
          ),
        ],
      ),
    );
  }
}

/// `Snelheid, km/u`, the unit softer.
class CardioName extends StatelessWidget {
  const CardioName(this.value, {super.key});

  final CardioValueRow value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text.rich(
      TextSpan(
        text: value.name,
        children: [
          if (value.unit.isNotEmpty)
            TextSpan(
              text: ', ${value.unit}',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
        ],
      ),
      style: theme.textTheme.bodyLarge,
    );
  }
}

class _GoalStepper extends StatelessWidget {
  const _GoalStepper({
    required this.amount,
    required this.unit,
    required this.less,
    required this.more,
    required this.onStep,
    required this.onType,
  });

  final String amount;
  final String unit;
  final String less;
  final String more;
  final ValueChanged<int> onStep;
  final VoidCallback onType;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        IconButton(
          tooltip: less,
          onPressed: () => onStep(-1),
          icon: const Icon(Icons.remove, size: 28),
        ),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            onTap: onType,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  text: amount,
                  children: [
                    TextSpan(
                      text: ' $unit',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w400,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
                style: theme.textTheme.displaySmall?.copyWith(
                  fontSize: 56,
                  height: 1.1,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -2.5,
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: more,
          onPressed: () => onStep(1),
          icon: const Icon(Icons.add, size: 28),
        ),
      ],
    );
  }
}
