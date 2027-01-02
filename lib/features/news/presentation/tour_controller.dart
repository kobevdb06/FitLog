import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/app/app_state.dart';
import '../../../core/calc/muscle_groups.dart';
import '../../../core/db/database.dart';
import '../../../core/formatting/formatters.dart';
import '../../../routing/open_workout.dart';
import '../../../routing/router.dart';
import '../../../routing/routes.dart';
import '../../exercises/presentation/exercise_providers.dart';
import '../../health/data/screen_times.dart';
import '../../health/presentation/phone_sleep_providers.dart';
import '../../routines/presentation/quick_start_providers.dart';
import '../../settings/presentation/about_screen.dart';
import '../domain/news.dart';
import 'tour_sheets.dart';

/// The tour while it goes along the pages: its stops, and the one it is at.
class TourState {
  const TourState({required this.stops, required this.at, this.back});

  final List<NewsItem> stops;
  final int at;

  /// Set when you look at one stop again: what comes back after it.
  final Future<void> Function()? back;

  NewsItem get item => stops[at];
  NewsStop get stop => item.stop!;
  bool get isLast => at == stops.length - 1;
}

/// The list the tour goes by. Another one in the tests.
final newsProvider = Provider<List<NewsVersion>>((ref) => kNews);

/// The version this app is. Another one in the tests.
final newsVersionProvider = Provider<String>((ref) => AboutScreen.appVersion);

final tourProvider = NotifierProvider<Tour, TourState?>(Tour.new);

/// The tour after an update: when it starts, where it goes, and what you saw
/// of it (DECISIONS 406).
///
/// It writes four columns of the settings and nothing else: nothing in the
/// logbook changes by it.
class Tour extends Notifier<TourState?> {
  /// The app was opened, and it has not been decided yet whether there is
  /// something to show: a workout goes on, or another page came first.
  bool _waiting = false;
  bool _busy = false;

  /// A page of the tour lies on top, for the next one to replace.
  bool _pushed = false;

  @override
  TourState? build() => null;

  GoRouter get _router => ref.read(routerProvider);

  AppDatabase get _db => ref.read(databaseProvider);

  List<NewsVersion> get _news => ref.read(newsProvider);

  Future<void> _save(AppSettingsTableCompanion changes) =>
      _db.settingsDao.updateSettings(changes);

  static Set<String> seenIn(AppSettingsRow settings) => {
    for (final id in settings.newsSeen.split(','))
      if (id.isNotEmpty) id,
  };

  // --- Starting -------------------------------------------------------------

  /// Right after the database opened.
  Future<void> opened() {
    // Locked halfway: what was open is gone.
    state = null;
    _waiting = true;
    return maybeStart();
  }

  /// Shows what there is to show, if this is the moment: on Start, with
  /// nothing over it and nothing running. Otherwise it waits for the next
  /// time you come there.
  Future<void> maybeStart() async {
    if (!_waiting || _busy || state != null) return;
    if (ref.read(appControllerProvider) is! AppReady) return;
    _busy = true;
    Future<void> Function()? show;
    try {
      show = await _whatToShow();
    } on Object catch (error) {
      // A tour is never worth a start that goes wrong.
      debugPrint('FitLog: rondleiding niet gestart ($error)');
    } finally {
      _busy = false;
    }
    if (show != null && ref.mounted) await show();
  }

  Future<Future<void> Function()?> _whatToShow() async {
    final settings = await _db.settingsDao.getSettings();
    // A first start has nothing to compare with.
    if (!settings.onboardingDone) {
      _waiting = false;
      return null;
    }
    final version = ref.read(newsVersionProvider);
    final received = settings.newsVersion;
    final updated = received == null || isLater(version, received);
    if (!updated && !settings.tourRunning) {
      _waiting = false;
      return null;
    }

    if (await _db.workoutsDao.isRunning() ||
        await _db.cardioDao.runningRow() != null) {
      return null;
    }
    final skip = await _skips(settings);
    if (!ref.mounted ||
        ref.read(appControllerProvider) is! AppReady ||
        ref.read(pendingQuickStartProvider) != null ||
        openPath(_router) != Routes.dashboard ||
        _router.canPop()) {
      return null;
    }
    _waiting = false;

    // What came in between counts from the version you really knew, also
    // when a tour was left halfway.
    final before = settings.tourRunning ? settings.newsBefore : received;
    final seen = seenIn(settings);
    if (updated) {
      final fresh = newsAfter(received, news: _news);
      await _save(
        AppSettingsTableCompanion(
          newsVersion: Value(version),
          // Nothing new at all leaves the dots where they were.
          newsBefore: fresh.isEmpty ? const Value.absent() : Value(before),
          tourRunning: const Value(false),
        ),
      );
      // A version without a large change says nothing.
      if (!fresh.any((item) => item.isBig)) return null;
      final plan = planTour(
        newsAfter(before, news: _news),
        seen: seen,
        skip: skip,
      );
      if (plan == null) return null;
      return () => _begin(plan, known: received != null);
    }

    // Left halfway: asked once.
    await _save(const AppSettingsTableCompanion(tourRunning: Value(false)));
    final plan = planTour(
      newsAfter(settings.newsBefore, news: _news),
      seen: seen,
      skip: skip,
    );
    if (plan == null) return null;
    return () => _ask(plan);
  }

  /// What is switched on already, or cannot be on this phone.
  Future<bool Function(NewsItem item)> _skips(AppSettingsRow settings) async {
    final noNights =
        settings.phoneSleepEnabled ||
        settings.healthConnectEnabled ||
        await ref.read(screenAccessProvider.future) == ScreenAccess.unsupported;
    return (item) => switch (item.id) {
      'nacht-gsm' => noNights,
      _ => false,
    };
  }

  Future<void> _begin(TourPlan plan, {required bool known}) async {
    final context = _sheetContext;
    if (context == null) return;
    final yes = await showTourBegin(
      context,
      stops: plan.stops.length,
      total: known && plan.rest > 0 ? plan.total : null,
    );
    if (yes == true) await _run(plan);
  }

  Future<void> _ask(TourPlan plan) async {
    final context = _sheetContext;
    if (context == null) return;
    if (await showTourGoOn(context, plan) == true) await _run(plan);
  }

  /// From *Wat is er nieuw*: where you were, or all of it again.
  Future<void> startAgain() async {
    final settings = await _db.settingsDao.getSettings();
    final items = newsAfter(settings.newsBefore, news: _news);
    final skip = await _skips(settings);
    final seen = seenIn(settings);
    var plan = planTour(items, seen: seen, skip: skip);
    if (plan == null) {
      seen.removeAll([for (final item in items) item.id]);
      await _save(AppSettingsTableCompanion(newsSeen: Value(seen.join(','))));
      plan = planTour(items, seen: seen, skip: skip);
    }
    if (plan != null && ref.mounted) await _run(plan);
  }

  Future<void> _run(TourPlan plan) async {
    await _save(const AppSettingsTableCompanion(tourRunning: Value(true)));
    if (!ref.mounted) return;
    _pushed = false;
    _show(TourState(stops: plan.stops, at: plan.at));
  }

  /// One stop once more; then [back].
  void visit(NewsItem item, {required Future<void> Function() back}) {
    _pushed = false;
    _show(TourState(stops: [item], at: 0, back: back));
  }

  // --- Along the pages ------------------------------------------------------

  void _show(TourState next) {
    ref.read(tourExampleDoneProvider.notifier).reset();
    state = next;
    final stop = next.stop;
    if (stop.isTab) {
      _pushed = false;
      _router.go(stop.route);
    } else if (_pushed && _router.canPop()) {
      unawaited(_router.pushReplacement<void>(stop.route));
    } else {
      _pushed = true;
      unawaited(_router.push<void>(stop.route));
    }
  }

  /// *Volgende*, or *Klaar* at the last stop.
  Future<void> next() async {
    final now = state;
    if (now == null) return;
    if (now.back case final back?) {
      state = null;
      return back();
    }
    final settings = await _db.settingsDao.getSettings();
    final seen = seenIn(settings)..add(now.item.id);
    await _save(AppSettingsTableCompanion(newsSeen: Value(seen.join(','))));
    if (!ref.mounted || state != now) return;
    if (!now.isLast) {
      _show(TourState(stops: now.stops, at: now.at + 1));
      return;
    }
    state = null;
    // Over, unless you go on.
    await _save(const AppSettingsTableCompanion(tourRunning: Value(false)));
    final skip = await _skips(settings);
    if (!ref.mounted) return;
    final items = newsAfter(settings.newsBefore, news: _news);
    await _end(
      now.stops,
      more: planTour(items, seen: seen, skip: skip),
      small: [
        for (final item in items)
          if (!item.isBig) item,
      ],
    );
  }

  Future<void> _end(
    List<NewsItem> done, {
    required TourPlan? more,
    required List<NewsItem> small,
  }) async {
    await _toStart();
    final context = _sheetContext;
    if (context == null || !context.mounted) return;
    final answer = await showTourEnd(
      context,
      done: done,
      more: more == null
          ? 0
          : more.stops.length - more.at + more.later + small.length,
      small: more == null ? small : const [],
    );
    switch (answer) {
      case TourGoOn():
        if (more != null) await _run(more);
      case TourVisit(:final item):
        visit(
          item,
          back: () => _end(done, more: more, small: small),
        );
      case null:
        break;
    }
  }

  /// *Stoppen*, and the back button: you stay where you are, and the next
  /// start asks once whether you want to go on.
  void stop() {
    final now = state;
    if (now == null) return;
    state = null;
    if (now.back case final back?) {
      unawaited(back());
      return;
    }
    // An example is no page to be left on.
    if (now.stop.route.startsWith(Routes.tourExample('')) && _router.canPop()) {
      _router.pop();
    }
  }

  /// Start, and there.
  Future<void> _toStart() async {
    _router.go(Routes.dashboard);
    for (
      var frame = 0;
      frame < 10 && (openPath(_router) != Routes.dashboard || _router.canPop());
      frame++
    ) {
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  BuildContext? get _sheetContext {
    if (!ref.mounted) return null;
    final context =
        _router.routerDelegate.navigatorKey.currentState?.overlay?.context;
    return context != null && context.mounted ? context : null;
  }
}

/// Whether the button of the example that shows was tapped.
final tourExampleDoneProvider = NotifierProvider<TourExampleDone, bool>(
  TourExampleDone.new,
);

class TourExampleDone extends Notifier<bool> {
  @override
  bool build() => false;

  void tapped() => state = true;
  void reset() => state = false;
}

/// What the tour says once you tried what the item with this id asks, or
/// null as long as you have not. Every stop with an `attempt` has one.
final tourDoneProvider = Provider.autoDispose.family<String?, String>((
  ref,
  id,
) {
  String? example(String words) =>
      ref.watch(tourExampleDoneProvider) ? words : null;
  switch (id) {
    case 'zoek-op-lichaam':
      final chosen = ref.watch(exerciseFilterControllerProvider).mainMuscles;
      if (!MuscleGroup.chest.muscles.any(chosen.contains)) return null;
      final found = ref.watch(filteredExercisesProvider).value;
      return found == null
          ? 'Gelukt'
          : 'Gelukt, ${Formatters.amount(found.length, 'oefening', 'oefeningen')} '
                'voor je borst';
    case 'nacht-gsm':
      return ref.watch(phoneSleepOnProvider)
          ? 'Gelukt, je volgende nacht komt vanzelf'
          : null;
    case 'coach-training':
      return example('Gelukt. Zo zet je het in je eigen training');
    case 'dropset':
      return example('Gelukt, de set en zijn drop in één tik');
    default:
      return null;
  }
});
