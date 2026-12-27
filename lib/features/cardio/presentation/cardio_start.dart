import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/calc/cardio.dart';
import '../../../core/db/dao/cardio_dao.dart';
import '../../../core/util/notification_service.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../routing/routes.dart';

/// Whether a start is under way: a second tap meanwhile does nothing.
bool _starting = false;

/// Starts on [machineId] and steps into it. With something running already -
/// cardio or a workout - it offers to go back to that instead: one session at
/// a time.
///
/// From a page that is about starting, [replace] puts the session in its
/// place: hiding the session then ends on Trainen.
Future<void> startCardio(
  BuildContext context,
  WidgetRef ref, {
  required String machineId,
  CardioGoal? goal,
  double? goalAmount,
  Map<String, double> starts = const {},
  bool replace = false,
}) async {
  if (_starting) return;
  _starting = true;
  try {
    final db = ref.read(databaseProvider);
    final router = GoRouter.of(context);
    final cardio = await db.cardioDao.runningRow();
    final workout = await db.workoutsDao.getActiveWorkoutRow();
    if (!context.mounted) return;
    if (cardio != null || workout != null) {
      final resume = await confirm(
        context,
        title: cardio != null
            ? 'Er loopt al een cardiosessie'
            : 'Er loopt al een workout',
        message:
            'Je kunt maar een sessie tegelijk loggen. Ga verder met die '
            'sessie of rond ze eerst af.',
        confirmLabel: 'Ga verder',
      );
      if (resume) {
        router.push(cardio != null ? Routes.cardioRunning : Routes.workout);
      }
      return;
    }
    // As at the start of a workout: without it Android shows nothing of it.
    unawaited(NotificationService.instance.ensurePermission());
    await db.cardioDao.start(
      machineId: machineId,
      goal: goal,
      goalAmount: goalAmount,
      starts: starts,
    );
    if (replace) {
      router.pushReplacement(Routes.cardioRunning);
    } else {
      router.push(Routes.cardioRunning);
    }
  } finally {
    _starting = false;
  }
}

/// The settings [last] began with, of those the machine still shows.
Map<String, double> startsOf(CardioMachine machine, CardioDetail? last) => {
  for (final value in machine.during)
    if (last?.changes[value.id]?.firstOrNull case final first?)
      value.id: first.amount,
};
