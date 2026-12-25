import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/calc/cardio.dart';
import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/rows.dart';
import '../../../routing/routes.dart';
import '../domain/cardio_text.dart';
import 'cardio_icons.dart';
import 'cardio_providers.dart';
import 'cardio_setup_screen.dart';
import 'cardio_start.dart';

/// The third half of Trainen: the machines of your gym, the last session to
/// do again, and this week (DECISIONS 384).
class CardioView extends ConsumerWidget {
  const CardioView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final machines = ref.watch(cardioMachinesProvider);
    final sessions = ref.watch(finishedCardioProvider);
    return Arriving(
      child: machines.when(
        loading: () => const PageLoading(),
        error: (error, _) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(cardioMachinesProvider),
        ),
        data: (machines) => machines.isEmpty
            ? const _FirstTime()
            : !sessions.hasValue
            ? const PageLoading()
            : _Overview(machines: machines, sessions: sessions.value!),
      ),
    );
  }
}

/// What stands on the right of the title while cardio shows.
class CardioShelfActions extends ConsumerWidget {
  const CardioShelfActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final machines = ref.watch(cardioMachinesProvider).value ?? const [];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (machines.isNotEmpty)
          IconButton(
            tooltip: 'Toestellen aanpassen',
            onPressed: () => context.push(Routes.cardioSetup),
            icon: const Icon(Icons.edit_outlined),
          ),
        PopupMenuButton<String>(
          popUpAnimationStyle: AppMotion.popup,
          tooltip: 'Meer',
          onSelected: (route) => context.push(route),
          itemBuilder: (context) => [
            menuItem(
              value: Routes.cardioSetup,
              icon: Icons.add,
              label: 'Toestel toevoegen',
            ),
            menuItem(
              value: Routes.history,
              icon: Icons.history,
              label: 'Geschiedenis',
            ),
          ],
        ),
      ],
    );
  }
}

class _FirstTime extends StatelessWidget {
  const _FirstTime();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (final kind in const [
                  CardioMachineKind.treadmill,
                  CardioMachineKind.bike,
                  CardioMachineKind.rower,
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        shape: BoxShape.circle,
                      ),
                      child: MachineIcon(kind),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              'Welke cardio heeft jouw fitness?',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontSize: 26,
                height: 1.2,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Kies je toestellen en zeg wat er op hun scherm staat. FitLog '
              'houdt zelf de tijd bij.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            FilledButton(
              onPressed: () => context.push(Routes.cardioSetup),
              child: const Text('Toestellen kiezen'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Overview extends ConsumerWidget {
  const _Overview({required this.machines, required this.sessions});

  final List<CardioMachine> machines;
  final List<CardioDetail> sessions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final running = ref.watch(runningCardioProvider).value;
    final latest = <String, CardioDetail>{};
    for (final s in sessions) {
      latest[s.machine.id] ??= s;
    }
    // The last one done on a machine that is still in the list.
    final again = sessions
        .where((s) => machines.any((m) => m.id == s.machine.id))
        .firstOrNull;
    final week = cardioThisWeek(sessions, now);
    final time = week.fold(Duration.zero, (sum, s) => sum + s.time);
    final kcal = [for (final s in week) ?s.kcal];

    return ListView(
      padding: EdgeInsets.only(
        bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (running != null)
          _Lead(
            label: 'Je sessie loopt',
            title: running.machine.name,
            detail: running.isPaused ? 'Gepauzeerd' : '',
            action: 'Ga verder',
            onPressed: () => context.push(Routes.cardioRunning),
          )
        else if (again != null)
          _Lead(
            label: 'Zoals ${cardioDay(again.startedAt, now)}',
            title: again.machine.name,
            detail: cardioInShort(again),
            action: 'Start',
            onPressed: () => unawaited(
              startCardio(
                context,
                ref,
                machineId: again.machine.id,
                goal: again.goal,
                goalAmount: again.row.goalAmount,
                starts: startsOf(
                  machines.firstWhere((m) => m.id == again.machine.id),
                  again,
                ),
              ),
            ),
          ),
        const SectionHeader('Jouw toestellen'),
        CardioTiles(
          children: [
            for (final machine in machines)
              _MachineTile(
                machine: machine,
                hint: switch (latest[machine.id]) {
                  null => 'Nog niet gebruikt',
                  final s =>
                    '${Formatters.capitalised(cardioDay(s.startedAt, now))}, '
                        '${s.km == null ? Formatters.durationWords(s.time.inSeconds) : Formatters.unbroken('${cardioKm(s.km!)} km')}',
                },
              ),
            const _AddTile(),
          ],
        ),
        if (week.isNotEmpty) ...[
          const SectionHeader('Deze week'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kPageInset),
            child: StatRow(
              children: [
                StatTile(
                  label: 'Tijd',
                  value: Formatters.durationWords(time.inSeconds),
                ),
                StatTile(label: 'Keer', value: '${week.length}'),
                if (kcal.isNotEmpty)
                  StatTile(
                    label: 'Kcal',
                    value: Formatters.number(
                      kcal.fold(0.0, (a, b) => a + b).roundToDouble(),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Lead extends StatelessWidget {
  const _Lead({
    required this.label,
    required this.title,
    required this.detail,
    required this.action,
    required this.onPressed,
  });

  final String label;
  final String title;
  final String detail;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: muted),
        const SizedBox(height: 2),
        PageTitle(title),
        if (detail.isNotEmpty) Text(detail, style: muted),
      ],
    );
    final button = FilledButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.play_arrow),
      label: Text(action),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kPageInset,
        AppSpacing.lg,
        kPageInset,
        0,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) =>
            title.length <= 14 &&
                constraints.maxWidth >
                    MediaQuery.textScalerOf(context).scale(240)
            ? Row(
                children: [
                  Expanded(child: words),
                  const SizedBox(width: AppSpacing.md),
                  button,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  words,
                  const SizedBox(height: AppSpacing.md),
                  button,
                ],
              ),
      ),
    );
  }
}

class _MachineTile extends StatelessWidget {
  const _MachineTile({required this.machine, required this.hint});

  final CardioMachine machine;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      child: AppCard(
        onTap: () => context.push(Routes.cardioStart(machine.id)),
        padding: const EdgeInsets.all(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 96),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              MachineIcon(machine.kind),
              const SizedBox(height: AppSpacing.md),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    machine.name,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    hint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Room for one more, with a dashed edge.
class _AddTile extends StatelessWidget {
  const _AddTile();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Semantics(
      button: true,
      child: CustomPaint(
        painter: _DashedEdge(AppColors.edgeOf(context)),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            onTap: () => context.push(Routes.cardioSetup),
            child: Container(
              constraints: const BoxConstraints(minHeight: 124),
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(Icons.add, size: 28, color: muted),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Toestel toevoegen',
                    style: theme.textTheme.bodyLarge?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedEdge extends CustomPainter {
  const _DashedEdge(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final edge = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.75),
          const Radius.circular(AppSpacing.radiusLg),
        ),
      );
    for (final metric in edge.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 9) {
        canvas.drawPath(metric.extractPath(at, at + 5), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedEdge old) => old.color != color;
}
