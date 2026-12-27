import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/db/dao/cardio_dao.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/util/feedback_service.dart';
import '../../../core/util/notification_service.dart';
import '../data/cardio_notice_channel.dart';
import '../domain/cardio_notice_text.dart';
import 'cardio_providers.dart';

part 'cardio_notice.g.dart';

/// Where the notification of a running session goes: the phone's, or a
/// test's.
abstract interface class CardioNoticePoster {
  Future<void> show(CardioNoticeWords notice, {required String sessionId});
  Future<void> cancel();
}

/// On Android it is FitLog's own, with a bar and buttons; elsewhere the
/// plugin's.
class _SystemPoster implements CardioNoticePoster {
  const _SystemPoster();

  static const _android = CardioNoticeChannel();

  @override
  Future<void> show(
    CardioNoticeWords notice, {
    required String sessionId,
  }) async {
    if (!Platform.isAndroid) {
      return NotificationService.instance.showCardio(
        title: notice.title,
        body: notice.body,
      );
    }
    try {
      await _android.show(notice, sessionId: sessionId);
    } on Object catch (error) {
      // A session must never fail because a notification would not go up.
      debugPrint('FitLog: cardiomelding niet getoond ($error)');
    }
  }

  @override
  Future<void> cancel() async {
    if (!Platform.isAndroid) return NotificationService.instance.cancelCardio();
    try {
      await _android.cancel();
    } on Object catch (error) {
      debugPrint('FitLog: cardiomelding niet weggehaald ($error)');
    }
  }
}

@Riverpod(keepAlive: true)
CardioNoticePoster cardioNoticePoster(Ref ref) => const _SystemPoster();

/// Where Pauze and Verder come in: the phone's channel, or none.
@Riverpod(keepAlive: true)
CardioNoticeChannel? cardioNoticeChannel(Ref ref) =>
    Platform.isAndroid ? const CardioNoticeChannel() : null;

/// Keeps the notification of a running session in step with it. Android moves
/// the time and the bar in it by itself, so it is only posted again when that
/// went another way: a pause, another speed, another goal (DECISIONS 388).
@Riverpod(keepAlive: true)
class CardioNotice extends _$CardioNotice {
  String? _shown;
  int _generation = 0;

  @override
  void build() {
    ref.listen(runningCardioProvider, (_, next) {
      if (next.hasValue) unawaited(_post(next.value));
    }, fireImmediately: true);
    ref.listen(settingsProvider.select((s) => s.value?.restSoundEnabled), (
      _,
      _,
    ) {
      final running = ref.read(runningCardioProvider);
      if (running.hasValue) unawaited(_post(running.value));
    });
    final channel = ref.read(cardioNoticeChannelProvider);
    channel?.listen(onToggle: toggle, onGoal: _goal);
    ref.onDispose(() => channel?.stop());
  }

  /// Pauze or Verder, tapped in the notification of [sessionId]. Answers once
  /// the notification shows it: Android may freeze FitLog again after that.
  Future<void> toggle(String sessionId) async {
    final dao = ref.read(databaseProvider).cardioDao;
    final row = await dao.runningRow();
    if (row == null || row.id != sessionId) return;
    if (row.pausedAt == null) {
      await dao.pause(sessionId);
    } else {
      await dao.resume(sessionId);
    }
    await _post(await dao.watchRunning().first);
  }

  void _goal() {
    final sound = ref.read(settingsProvider).value?.restSoundEnabled ?? true;
    unawaited(FeedbackService(setCheckSoundEnabled: sound).restFinished());
  }

  Future<void> _post(CardioDetail? session) async {
    final generation = ++_generation;
    final poster = ref.read(cardioNoticePosterProvider);
    if (session == null) {
      if (_shown == '') return;
      _shown = '';
      await poster.cancel();
      return;
    }
    final sound = ref.read(settingsProvider).value?.restSoundEnabled ?? true;
    final behindPin = !await wordsInNotifications(ref);
    if (generation != _generation) return;
    final row = session.row;
    // The speeds count for the distance: how far you are, and when you are
    // there.
    final speeds = [
      for (final change in session.speeds)
        '${change.at.inMilliseconds}:${change.amount}',
    ];
    final key = [
      row.id,
      row.startedAt,
      row.pausedAt,
      row.pausedMs,
      row.goal,
      row.goalAmount,
      session.machine.name,
      if (session.goal != null) ...speeds,
      sound,
      behindPin,
    ].join('|');
    if (key == _shown) return;
    _shown = key;
    await poster.show(
      CardioNoticeWords.of(
        session,
        now: DateTime.now(),
        behindPin: behindPin,
        sound: sound,
      ),
      sessionId: session.id,
    );
  }
}
