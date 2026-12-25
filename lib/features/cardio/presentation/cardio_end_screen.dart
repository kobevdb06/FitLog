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
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/rows.dart';
import '../../../core/widgets/settings_list.dart';
import '../../../routing/routes.dart';
import '../domain/cardio_text.dart';
import 'cardio_providers.dart';
import 'cardio_session_screen.dart';
import 'cardio_start_screen.dart';

/// What the machine says when you stop, taken over by hand. Without
/// [sessionId] for the one that is going on; with it, the numbers of one that
/// is over, to put right.
class CardioEndScreen extends ConsumerStatefulWidget {
  const CardioEndScreen({super.key, this.sessionId});

  final String? sessionId;

  @override
  ConsumerState<CardioEndScreen> createState() => _CardioEndScreenState();
}

class _CardioEndScreenState extends ConsumerState<CardioEndScreen> {
  /// What was filled in, by value; null for one that was cleared.
  final Map<String, double?> _typed = {};

  /// The session as it was last seen: while saving, nothing runs any more.
  CardioDetail? _session;
  bool _saving = false;

  Future<void> _save(CardioDetail session, Map<String, double> results) async {
    if (_saving) return;
    setState(() => _saving = true);
    await ref.read(databaseProvider).cardioDao.finish(session.id, results);
    if (!mounted) return;
    if (widget.sessionId != null) {
      context.pop();
      return;
    }
    // This page and the session under it make way for the summary.
    if (context.canPop()) context.pop();
    context.pushReplacement(Routes.cardioSummary(session.id));
  }

  Future<void> _discard(CardioDetail session) async {
    final sure = await confirm(
      context,
      title: 'Sessie weggooien?',
      message: 'Er wordt niets van bewaard.',
      confirmLabel: 'Weggooien',
      destructive: true,
    );
    if (!sure || !mounted) return;
    setState(() => _saving = true);
    await ref.read(databaseProvider).cardioDao.deleteSession(session.id);
    if (mounted) context.go(Routes.train);
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.sessionId;
    final seen = id == null
        ? ref.watch(runningCardioProvider).value
        : ref.watch(cardioSessionProvider(id)).value;
    if (!_saving && seen != null) _session = seen;
    final session = _session;
    if (session == null) {
      return Scaffold(appBar: AppBar(), body: const PageLoading());
    }
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final now = DateTime.now();
    final time = session.elapsedAt(now);
    final before =
        (ref.watch(machineSessionsProvider(session.machine.id)).value ??
                const <CardioDetail>[])
            .where(
              (s) =>
                  s.id != session.id && s.startedAt.isBefore(session.startedAt),
            )
            .firstOrNull;
    // Also what is switched off by now, when this session has it.
    final values = [
      for (final v in session.machine.values)
        if (!v.isDuring && (v.isOn || session.results[v.id] != null)) v,
    ];
    final reckoned = id == null ? session.reckonedKm(now) : null;

    double? amountOf(CardioValueRow value) {
      if (_typed.containsKey(value.id)) return _typed[value.id];
      if (session.results[value.id] case final amount?) return amount;
      return value.what == CardioRole.distance && (reckoned ?? 0) >= 0.01
          ? (reckoned! * 100).roundToDouble() / 100
          : null;
    }

    String? hintOf(CardioValueRow value) {
      if (value.what == CardioRole.distance &&
          (reckoned ?? 0) >= 0.01 &&
          !_typed.containsKey(value.id)) {
        return 'Berekend uit je snelheid';
      }
      final was = before?.results[value.id];
      return was == null
          ? null
          : '${Formatters.capitalised(cardioDay(before!.startedAt, now))} '
                '${cardioAmount(was, value.what)}';
    }

    final results = {for (final v in values) v.id: ?amountOf(v)};
    final km = [
      for (final v in values)
        if (v.what == CardioRole.distance) ?results[v.id],
    ].firstOrNull;
    final amount = session.row.goalAmount;
    final reached = switch (session.goal) {
      CardioGoal.distance => (km ?? reckoned ?? 0) >= (amount ?? 0) - 0.005,
      _ => cardioGoalReached(session, time) ?? false,
    };
    final aim = switch (session.goal) {
      null => '',
      CardioGoal.time => '${Formatters.number(amount!)} minuten',
      CardioGoal.distance => '${cardioGoalAmount(amount!)} km',
    };
    final ticker = CardioTime(
      time: time,
      size: 64,
      part: session.goal == null
          ? null
          : session.goal == CardioGoal.distance
          ? ((km ?? reckoned ?? 0) / amount!).clamp(0.0, 1.0)
          : cardioPart(session, time),
      words: session.goal == null
          ? ''
          : reached
          ? 'Je doel van $aim is gehaald'
          : 'Je doel was $aim',
    );

    return Scaffold(
      appBar: CardioHeader(
        title: id == null ? 'Einde' : 'Cijfers aanpassen',
        sub: Text(
          values.isEmpty ? session.machine.name : 'Wat staat er op het scherm?',
        ),
        actions: [
          if (id == null)
            IconButton(
              tooltip: 'Sessie weggooien',
              onPressed: _saving ? null : () => unawaited(_discard(session)),
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        children: [
          ticker,
          if (values.isNotEmpty) ...[
            SettingsCard(
              children: [
                for (final value in values)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      kCardInset,
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CardioName(value),
                              if (hintOf(value) case final hint?)
                                Text(hint, style: muted),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        CardioField(
                          width: 92,
                          text: results[value.id] == null
                              ? ''
                              : cardioAmount(results[value.id], value.what),
                          said: value.name,
                          onTap: () async {
                            final typed = await askCardioAmount(
                              context,
                              value,
                              results[value.id],
                            );
                            if (typed == null || !mounted) return;
                            setState(() => _typed[value.id] = typed.number);
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: kPageInset),
              child: Text(
                'Wat je leeg laat, wordt niet bewaard.',
                style: muted,
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              if (id == null) ...[
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, AppSpacing.mainButton),
                    ),

                    onPressed: _saving
                        ? null
                        : () async {
                            await ref
                                .read(databaseProvider)
                                .cardioDao
                                .resume(session.id);
                            if (context.mounted) context.pop();
                          },
                    child: const Text(
                      'Verder trainen',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: FilledButton(
                  onPressed: _saving ? null : () => _save(session, results),
                  child: const Text('Opslaan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
