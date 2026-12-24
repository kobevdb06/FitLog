// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'today_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(startWeek)
final startWeekProvider = StartWeekProvider._();

final class StartWeekProvider
    extends $FunctionalProvider<List<StartDay>, List<StartDay>, List<StartDay>>
    with $Provider<List<StartDay>> {
  StartWeekProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'startWeekProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$startWeekHash();

  @$internal
  @override
  $ProviderElement<List<StartDay>> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  List<StartDay> create(Ref ref) {
    return startWeek(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<StartDay> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<StartDay>>(value),
    );
  }
}

String _$startWeekHash() => r'037cb0a308b539aebf05186cbdf236b7f5e4ea94';

/// The finished workouts of the seven training days from [monday].

@ProviderFor(weekWorkouts)
final weekWorkoutsProvider = WeekWorkoutsFamily._();

/// The finished workouts of the seven training days from [monday].

final class WeekWorkoutsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<WorkoutRow>>,
          List<WorkoutRow>,
          Stream<List<WorkoutRow>>
        >
    with $FutureModifier<List<WorkoutRow>>, $StreamProvider<List<WorkoutRow>> {
  /// The finished workouts of the seven training days from [monday].
  WeekWorkoutsProvider._({
    required WeekWorkoutsFamily super.from,
    required DateTime super.argument,
  }) : super(
         retry: null,
         name: r'weekWorkoutsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$weekWorkoutsHash();

  @override
  String toString() {
    return r'weekWorkoutsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<WorkoutRow>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<WorkoutRow>> create(Ref ref) {
    final argument = this.argument as DateTime;
    return weekWorkouts(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WeekWorkoutsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$weekWorkoutsHash() => r'6d9daa7c73071c72aa1a097898e70d866c0c7f21';

/// The finished workouts of the seven training days from [monday].

final class WeekWorkoutsFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<WorkoutRow>>, DateTime> {
  WeekWorkoutsFamily._()
    : super(
        retry: null,
        name: r'weekWorkoutsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The finished workouts of the seven training days from [monday].

  WeekWorkoutsProvider call(DateTime monday) =>
      WeekWorkoutsProvider._(argument: monday, from: this);

  @override
  String toString() => r'weekWorkoutsProvider';
}

/// The first exercise of the routine that has a line to show. Read again
/// after every workout.

@ProviderFor(todayLift)
final todayLiftProvider = TodayLiftFamily._();

/// The first exercise of the routine that has a line to show. Read again
/// after every workout.

final class TodayLiftProvider
    extends
        $FunctionalProvider<
          AsyncValue<TodayLift?>,
          TodayLift?,
          FutureOr<TodayLift?>
        >
    with $FutureModifier<TodayLift?>, $FutureProvider<TodayLift?> {
  /// The first exercise of the routine that has a line to show. Read again
  /// after every workout.
  TodayLiftProvider._({
    required TodayLiftFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'todayLiftProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$todayLiftHash();

  @override
  String toString() {
    return r'todayLiftProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<TodayLift?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<TodayLift?> create(Ref ref) {
    final argument = this.argument as String;
    return todayLift(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is TodayLiftProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$todayLiftHash() => r'048f48e3d8356b1da890c1079278e265c903691c';

/// The first exercise of the routine that has a line to show. Read again
/// after every workout.

final class TodayLiftFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<TodayLift?>, String> {
  TodayLiftFamily._()
    : super(
        retry: null,
        name: r'todayLiftProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The first exercise of the routine that has a line to show. Read again
  /// after every workout.

  TodayLiftProvider call(String routineId) =>
      TodayLiftProvider._(argument: routineId, from: this);

  @override
  String toString() => r'todayLiftProvider';
}

/// Every routine that is planned on at least one weekday.

@ProviderFor(scheduledRoutines)
final scheduledRoutinesProvider = ScheduledRoutinesProvider._();

/// Every routine that is planned on at least one weekday.

final class ScheduledRoutinesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<RoutineRow>>,
          List<RoutineRow>,
          Stream<List<RoutineRow>>
        >
    with $FutureModifier<List<RoutineRow>>, $StreamProvider<List<RoutineRow>> {
  /// Every routine that is planned on at least one weekday.
  ScheduledRoutinesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'scheduledRoutinesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$scheduledRoutinesHash();

  @$internal
  @override
  $StreamProviderElement<List<RoutineRow>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<RoutineRow>> create(Ref ref) {
    return scheduledRoutines(ref);
  }
}

String _$scheduledRoutinesHash() => r'ffb5a99317786b1064bedbdeda04389e66c20908';

/// The starred routines, the ones you actually do most often first.

@ProviderFor(favouriteRoutines)
final favouriteRoutinesProvider = FavouriteRoutinesProvider._();

/// The starred routines, the ones you actually do most often first.

final class FavouriteRoutinesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<RoutineRow>>,
          List<RoutineRow>,
          Stream<List<RoutineRow>>
        >
    with $FutureModifier<List<RoutineRow>>, $StreamProvider<List<RoutineRow>> {
  /// The starred routines, the ones you actually do most often first.
  FavouriteRoutinesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'favouriteRoutinesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$favouriteRoutinesHash();

  @$internal
  @override
  $StreamProviderElement<List<RoutineRow>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<RoutineRow>> create(Ref ref) {
    return favouriteRoutines(ref);
  }
}

String _$favouriteRoutinesHash() => r'645708f42c2a2844758b10fc41fd029f81ea3bd5';

/// The schema being followed, while it is between its first and its last
/// week: what the top of the ladder offers.

@ProviderFor(planToday)
final planTodayProvider = PlanTodayProvider._();

/// The schema being followed, while it is between its first and its last
/// week: what the top of the ladder offers.

final class PlanTodayProvider
    extends $FunctionalProvider<PlanToday?, PlanToday?, PlanToday?>
    with $Provider<PlanToday?> {
  /// The schema being followed, while it is between its first and its last
  /// week: what the top of the ladder offers.
  PlanTodayProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'planTodayProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$planTodayHash();

  @$internal
  @override
  $ProviderElement<PlanToday?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PlanToday? create(Ref ref) {
    return planToday(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlanToday? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlanToday?>(value),
    );
  }
}

String _$planTodayHash() => r'a6be085570b5cd5689b2fc51eb0540d890968baa';

/// Whether everything the top of Start is drawn from has answered once. Until
/// then the page stays empty: an app that just opened said for a moment that
/// you have no routines (DECISIONS 378).

@ProviderFor(startReady)
final startReadyProvider = StartReadyProvider._();

/// Whether everything the top of Start is drawn from has answered once. Until
/// then the page stays empty: an app that just opened said for a moment that
/// you have no routines (DECISIONS 378).

final class StartReadyProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether everything the top of Start is drawn from has answered once. Until
  /// then the page stays empty: an app that just opened said for a moment that
  /// you have no routines (DECISIONS 378).
  StartReadyProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'startReadyProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$startReadyHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return startReady(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$startReadyHash() => r'dd88cecd5a8b6eebac876301a65b79a2742da0db';

/// The three of them read as one answer.
///
/// A part that is still loading counts as empty, so the ladder falls through
/// to the rung below; the page waits for [startReady] before it shows any.

@ProviderFor(todayPlan)
final todayPlanProvider = TodayPlanProvider._();

/// The three of them read as one answer.
///
/// A part that is still loading counts as empty, so the ladder falls through
/// to the rung below; the page waits for [startReady] before it shows any.

final class TodayPlanProvider
    extends $FunctionalProvider<TodayPlan, TodayPlan, TodayPlan>
    with $Provider<TodayPlan> {
  /// The three of them read as one answer.
  ///
  /// A part that is still loading counts as empty, so the ladder falls through
  /// to the rung below; the page waits for [startReady] before it shows any.
  TodayPlanProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'todayPlanProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$todayPlanHash();

  @$internal
  @override
  $ProviderElement<TodayPlan> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  TodayPlan create(Ref ref) {
    return todayPlan(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TodayPlan value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TodayPlan>(value),
    );
  }
}

String _$todayPlanHash() => r'66df42045900a57ee00783b95612a8602da9b2e5';

/// The training widget on the home screen, kept in step with the logbook for
/// as long as it is open (DECISIONS 377).

@ProviderFor(todayWidgetSync)
final todayWidgetSyncProvider = TodayWidgetSyncProvider._();

/// The training widget on the home screen, kept in step with the logbook for
/// as long as it is open (DECISIONS 377).

final class TodayWidgetSyncProvider
    extends
        $FunctionalProvider<TodayWidgetSync, TodayWidgetSync, TodayWidgetSync>
    with $Provider<TodayWidgetSync> {
  /// The training widget on the home screen, kept in step with the logbook for
  /// as long as it is open (DECISIONS 377).
  TodayWidgetSyncProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'todayWidgetSyncProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$todayWidgetSyncHash();

  @$internal
  @override
  $ProviderElement<TodayWidgetSync> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  TodayWidgetSync create(Ref ref) {
    return todayWidgetSync(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TodayWidgetSync value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TodayWidgetSync>(value),
    );
  }
}

String _$todayWidgetSyncHash() => r'dff9bb87654534f3db99cf885c4a2aa0ab116fbe';
