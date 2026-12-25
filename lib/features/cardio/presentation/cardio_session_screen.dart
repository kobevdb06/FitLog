import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/cardio.dart';
import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/appear.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../routing/routes.dart';
import '../domain/cardio_text.dart';
import 'cardio_graph.dart';
import 'cardio_icons.dart';
import 'cardio_providers.dart';
import 'cardio_start_screen.dart';

/// Draws again every second, with the time it is. Nothing is counted: the
/// time follows from when it began (DECISIONS 384).
class EverySecond extends StatefulWidget {
  const EverySecond({super.key, required this.builder});

  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<EverySecond> createState() => _EverySecondState();
}

class _EverySecondState extends State<EverySecond> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, DateTime.now());
}

/// A name with a quiet line under it, and a way out on the left.
class CardioHeader extends StatelessWidget implements PreferredSizeWidget {
  const CardioHeader({
    super.key,
    required this.title,
    required this.sub,
    this.down = false,
    this.actions = const [],
  });

  final String title;
  final Widget sub;

  /// An arrow down: the session goes on behind it.
  final bool down;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(76);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppBar(
      toolbarHeight: 76,
      titleSpacing: 0,
      leading: down
          ? IconButton(
              tooltip: 'Verbergen',
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go(Routes.train),
              icon: const Icon(Icons.keyboard_arrow_down, size: 28),
            )
          : null,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontSize: 26,
                height: 1.15,
                letterSpacing: -0.7,
              ),
            ),
          ),
          DefaultTextStyle.merge(
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            maxLines: 1,
            // Smaller rather than cut off, with large text.
            child: FittedBox(fit: BoxFit.scaleDown, child: sub),
          ),
        ],
      ),
      actions: [
        ...actions,
        const SizedBox(width: AppSpacing.sm),
      ],
    );
  }
}

/// The time large, a bar when there is a goal, and a few words under it.
class CardioTime extends StatelessWidget {
  const CardioTime({
    super.key,
    required this.time,
    required this.words,
    this.part,
    this.quiet = false,
    this.size = 76,
  });

  final Duration time;
  final String words;

  /// How much of the goal is done; null without one.
  final double? part;
  final bool quiet;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kPageInset,
        AppSpacing.lg,
        kPageInset,
        AppSpacing.lg,
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              cardioClock(time),
              style: theme.textTheme.displaySmall?.copyWith(
                fontSize: size,
                height: 1,
                fontWeight: FontWeight.w500,
                letterSpacing: -size / 22,
                color: quiet ? theme.colorScheme.onSurfaceVariant : null,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (part case final part?)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: SizedBox(
                width: 220,
                // The words under it say the same.
                child: ExcludeSemantics(
                  child: MovingBar(
                    value: part,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          if (words.isNotEmpty)
            Text(
              words,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

/// How much of its goal [session] did after [time], from 0 to 1.
double? cardioPart(CardioDetail session, Duration time) {
  final amount = session.row.goalAmount;
  if (amount == null || amount <= 0) return null;
  final done = switch (session.goal) {
    CardioGoal.time => time.inMilliseconds / 60000,
    CardioGoal.distance =>
      session.km ?? session.reckonedKm(session.startedAt.add(time)) ?? 0,
    null => null,
  };
  return done == null ? null : (done / amount).clamp(0.0, 1.0);
}

/// The session that is going on: the time by itself, and a card for each
/// setting with how it went (DECISIONS 384).
class CardioSessionScreen extends ConsumerWidget {
  const CardioSessionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running = ref.watch(runningCardioProvider);
    final session = running.value;
    if (session == null) {
      return Scaffold(
        appBar: AppBar(),
        body: running.isLoading
            ? const PageLoading()
            : const EmptyState(
                icon: Icons.timer_off_outlined,
                title: 'Er loopt geen cardiosessie',
                message: 'Start er een bij Trainen, onder Cardio.',
              ),
      );
    }
    final dao = ref.read(databaseProvider).cardioDao;
    final paused = session.isPaused;

    // Stopping is a pause until it is saved: with the app closed on Einde,
    // nothing went on.
    Future<void> stop() async {
      await dao.pause(session.id);
      if (context.mounted) context.push(Routes.cardioEnd);
    }

    return Scaffold(
      appBar: CardioHeader(
        title: session.machine.name,
        down: true,
        sub: EverySecond(builder: (_, now) => Text(cardioLeft(session, now))),
      ),
      body: EverySecond(
        builder: (context, now) => _Running(session: session, now: now),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, AppSpacing.mainButton),
                  ),

                  onPressed: () =>
                      unawaited(paused ? stop() : dao.pause(session.id)),
                  child: Text(paused ? 'Stop' : 'Pauze'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton(
                  onPressed: () =>
                      unawaited(paused ? dao.resume(session.id) : stop()),
                  child: Text(paused ? 'Verder' : 'Stop'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Running extends StatelessWidget {
  const _Running({required this.session, required this.now});

  final CardioDetail session;
  final DateTime now;

  String _words() {
    if (session.row.pausedAt case final since?) {
      final still = now.difference(DateTime.fromMillisecondsSinceEpoch(since));
      return 'De tijd staat ${cardioClock(still)} stil';
    }
    final km = session.reckonedKm(now);
    final amount = session.row.goalAmount;
    return switch (session.goal) {
      CardioGoal.time =>
        'van ${Formatters.number(amount!)} ${amount == 1 ? 'minuut' : 'minuten'}',
      CardioGoal.distance =>
        'Ongeveer ${cardioKm(km ?? 0)} van ${cardioGoalAmount(amount!)} km',
      null => km == null ? '' : 'Ongeveer ${cardioKm(km)} km',
    };
  }

  @override
  Widget build(BuildContext context) {
    final time = session.elapsedAt(now);
    final goal = session.goal == CardioGoal.time
        ? Duration(milliseconds: (session.row.goalAmount! * 60000).round())
        : null;
    // Past the goal the line takes the whole width again.
    final end = goal != null && goal > time ? goal : null;
    final values = session.machine.during;
    // The time stands under the last graph there is.
    final lastDrawn = values.lastIndexWhere(
      (v) => (session.changes[v.id] ?? const []).isNotEmpty,
    );
    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      children: [
        CardioTime(
          time: time,
          words: _words(),
          part: cardioPart(session, time),
          quiet: session.isPaused,
        ),
        for (final (i, value) in values.indexed)
          _ValueCard(
            key: ValueKey(value.id),
            session: session,
            value: value,
            time: time,
            end: end,
            axis: i == lastDrawn,
          ),
      ],
    );
  }
}

/// One setting: what it stands at, a button each way, and its graph.
class _ValueCard extends ConsumerWidget {
  const _ValueCard({
    super.key,
    required this.session,
    required this.value,
    required this.time,
    required this.end,
    required this.axis,
  });

  final CardioDetail session;
  final CardioValueRow value;
  final Duration time;
  final Duration? end;
  final bool axis;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final changes = session.changes[value.id] ?? const [];
    final amount = changes.lastOrNull?.amount;
    final dao = ref.read(databaseProvider).cardioDao;

    void step(int by) => unawaited(
      dao.changeValue(
        session.id,
        value.id,
        (amount) => cardioStepped(amount ?? 0, value.what, by),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(
          18,
          AppSpacing.md,
          14,
          AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    hint: '${value.name} intypen',
                    child: InkWell(
                      onTap: () async {
                        final typed = await askCardioAmount(
                          context,
                          value,
                          amount,
                        );
                        if (typed?.number case final amount?) {
                          await dao.changeValue(
                            session.id,
                            value.id,
                            (_) => amount,
                          );
                        }
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 52),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CardioIcon(value.icon, size: 18, color: muted),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    value.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text.rich(
                                TextSpan(
                                  text: cardioAmount(amount, value.what),
                                  children: [
                                    if (value.unit.isNotEmpty)
                                      TextSpan(
                                        text: ' ${value.unit}',
                                        style: theme.textTheme.bodyLarge
                                            ?.copyWith(
                                              color: muted,
                                              letterSpacing: 0,
                                            ),
                                      ),
                                  ],
                                ),
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  fontSize: 28,
                                  height: 1.1,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: -0.8,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                StepButton(
                  icon: Icons.remove,
                  label: '${value.name} lager',
                  onStep: () => step(-1),
                ),
                const SizedBox(width: 10),
                StepButton(
                  icon: Icons.add,
                  label: '${value.name} hoger',
                  onStep: () => step(1),
                ),
              ],
            ),
            if (changes.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Semantics(
                button: true,
                hint: 'Verloop groot openen',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => context.push(Routes.cardioCourse),
                  child: CardioGraph(
                    name: value.name,
                    changes: changes,
                    now: time,
                    end: end,
                    dot: true,
                  ),
                ),
              ),
            ],
            if (axis) CardioAxis(end: end == null ? 'Nu' : cardioClock(end!)),
          ],
        ),
      ),
    );
  }
}

/// A round button that goes on for as long as you hold it.
class StepButton extends StatefulWidget {
  const StepButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onStep,
  });

  final IconData icon;
  final String label;
  final VoidCallback onStep;

  @override
  State<StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<StepButton> {
  Timer? _held;

  void _stop() {
    _held?.cancel();
    _held = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    onTap: widget.onStep,
    excludeSemantics: true,
    child: GestureDetector(
      onLongPressStart: (_) => _held = Timer.periodic(
        const Duration(milliseconds: 120),
        (_) => widget.onStep(),
      ),
      onLongPressEnd: (_) => _stop(),
      onLongPressCancel: _stop,
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onStep,
          child: SizedBox.square(
            dimension: 52,
            child: Icon(widget.icon, size: 24),
          ),
        ),
      ),
    ),
  );
}

/// All graphs large under each other; a finger over them reads off what stood
/// at that moment.
class CardioCourseScreen extends ConsumerStatefulWidget {
  const CardioCourseScreen({super.key});

  @override
  ConsumerState<CardioCourseScreen> createState() => _CardioCourseScreenState();
}

class _CardioCourseScreenState extends ConsumerState<CardioCourseScreen> {
  /// Where the finger was, as a part of the time then; null follows along.
  Duration? _at;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(runningCardioProvider).value;
    if (session == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return EverySecond(
      builder: (context, now) {
        final time = session.elapsedAt(now);
        final at = _at == null || _at! > time ? time : _at!;
        return Scaffold(
          appBar: CardioHeader(
            title: 'Verloop',
            sub: Text('${session.machine.name}, nu ${cardioClock(time)}'),
          ),
          body: ListView(
            padding: EdgeInsets.only(
              bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  kPageInset,
                  AppSpacing.sm,
                  kPageInset,
                  AppSpacing.md,
                ),
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 10,
                  children: [
                    Text(
                      cardioClock(at),
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontSize: 40,
                        height: 1,
                        letterSpacing: -1.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      'Veeg om terug te kijken',
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
              for (final value in session.courses)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: AppCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            CardioIcon(value.icon, size: 20, color: muted),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                value.name,
                                style: theme.textTheme.bodyLarge,
                              ),
                            ),
                            Text(
                              withUnit(
                                cardioAmount(
                                  cardioAt(session.changes[value.id]!, at),
                                  value.what,
                                ),
                                value.unit,
                              ),
                              style: rowValueStyle(context),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            void read(double x) => setState(
                              () => _at =
                                  time *
                                  (x / constraints.maxWidth).clamp(0.0, 1.0),
                            );
                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapDown: (d) => read(d.localPosition.dx),
                              onHorizontalDragStart: (d) =>
                                  read(d.localPosition.dx),
                              onHorizontalDragUpdate: (d) =>
                                  read(d.localPosition.dx),
                              child: CardioGraph(
                                name: value.name,
                                changes: session.changes[value.id]!,
                                now: time,
                                height: 104,
                                cursor: at,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 30),
                child: CardioAxis(end: 'Nu'),
              ),
            ],
          ),
        );
      },
    );
  }
}
