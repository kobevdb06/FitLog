// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'day_plan_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// This week's proposal for the kcal target, or null (DECISIONS 330).

@ProviderFor(adaptProposal)
final adaptProposalProvider = AdaptProposalProvider._();

/// This week's proposal for the kcal target, or null (DECISIONS 330).

final class AdaptProposalProvider
    extends
        $FunctionalProvider<
          AsyncValue<AdaptProposal?>,
          AdaptProposal?,
          FutureOr<AdaptProposal?>
        >
    with $FutureModifier<AdaptProposal?>, $FutureProvider<AdaptProposal?> {
  /// This week's proposal for the kcal target, or null (DECISIONS 330).
  AdaptProposalProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'adaptProposalProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$adaptProposalHash();

  @$internal
  @override
  $FutureProviderElement<AdaptProposal?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<AdaptProposal?> create(Ref ref) {
    return adaptProposal(ref);
  }
}

String _$adaptProposalHash() => r'a0b7d5b11cafac2415188840906d4102ceb17e1b';

/// How much more or less [day] gets than the daily target: + on a training
/// day, − on a rest day, 0 for no shift (DECISIONS 331).

@ProviderFor(dayShift)
final dayShiftProvider = DayShiftFamily._();

/// How much more or less [day] gets than the daily target: + on a training
/// day, − on a rest day, 0 for no shift (DECISIONS 331).

final class DayShiftProvider
    extends $FunctionalProvider<AsyncValue<double>, double, FutureOr<double>>
    with $FutureModifier<double>, $FutureProvider<double> {
  /// How much more or less [day] gets than the daily target: + on a training
  /// day, − on a rest day, 0 for no shift (DECISIONS 331).
  DayShiftProvider._({
    required DayShiftFamily super.from,
    required int super.argument,
  }) : super(
         retry: null,
         name: r'dayShiftProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$dayShiftHash();

  @override
  String toString() {
    return r'dayShiftProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<double> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<double> create(Ref ref) {
    final argument = this.argument as int;
    return dayShift(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is DayShiftProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$dayShiftHash() => r'0054922c3b69966ca60f7abdf21603678fdec0a1';

/// How much more or less [day] gets than the daily target: + on a training
/// day, − on a rest day, 0 for no shift (DECISIONS 331).

final class DayShiftFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<double>, int> {
  DayShiftFamily._()
    : super(
        retry: null,
        name: r'dayShiftProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// How much more or less [day] gets than the daily target: + on a training
  /// day, − on a rest day, 0 for no shift (DECISIONS 331).

  DayShiftProvider call(int day) =>
      DayShiftProvider._(argument: day, from: this);

  @override
  String toString() => r'dayShiftProvider';
}

/// Changes whenever a planned routine or a schema does, so a training day
/// follows the plan (DECISIONS 331).

@ProviderFor(scheduleInputs)
final scheduleInputsProvider = ScheduleInputsProvider._();

/// Changes whenever a planned routine or a schema does, so a training day
/// follows the plan (DECISIONS 331).

final class ScheduleInputsProvider
    extends $FunctionalProvider<AsyncValue<String>, String, Stream<String>>
    with $FutureModifier<String>, $StreamProvider<String> {
  /// Changes whenever a planned routine or a schema does, so a training day
  /// follows the plan (DECISIONS 331).
  ScheduleInputsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'scheduleInputsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$scheduleInputsHash();

  @$internal
  @override
  $StreamProviderElement<String> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<String> create(Ref ref) {
    return scheduleInputs(ref);
  }
}

String _$scheduleInputsHash() => r'4f91bacbc45f6b6c458b2aa2d160ec7317fd92ca';

/// The targets of [day]: the daily ones with the shift of a training or
/// rest day in the kcal and the carbohydrates (4 kcal a gram, kept as a
/// fraction so kcal and grams stay the same; only the screen rounds).

@ProviderFor(dayTargets)
final dayTargetsProvider = DayTargetsFamily._();

/// The targets of [day]: the daily ones with the shift of a training or
/// rest day in the kcal and the carbohydrates (4 kcal a gram, kept as a
/// fraction so kcal and grams stay the same; only the screen rounds).

final class DayTargetsProvider
    extends
        $FunctionalProvider<
          NutritionTargets,
          NutritionTargets,
          NutritionTargets
        >
    with $Provider<NutritionTargets> {
  /// The targets of [day]: the daily ones with the shift of a training or
  /// rest day in the kcal and the carbohydrates (4 kcal a gram, kept as a
  /// fraction so kcal and grams stay the same; only the screen rounds).
  DayTargetsProvider._({
    required DayTargetsFamily super.from,
    required int super.argument,
  }) : super(
         retry: null,
         name: r'dayTargetsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$dayTargetsHash();

  @override
  String toString() {
    return r'dayTargetsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<NutritionTargets> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  NutritionTargets create(Ref ref) {
    final argument = this.argument as int;
    return dayTargets(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NutritionTargets value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NutritionTargets>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DayTargetsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$dayTargetsHash() => r'c0fc067a29ff700910481597f2453ca558c9607a';

/// The targets of [day]: the daily ones with the shift of a training or
/// rest day in the kcal and the carbohydrates (4 kcal a gram, kept as a
/// fraction so kcal and grams stay the same; only the screen rounds).

final class DayTargetsFamily extends $Family
    with $FunctionalFamilyOverride<NutritionTargets, int> {
  DayTargetsFamily._()
    : super(
        retry: null,
        name: r'dayTargetsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The targets of [day]: the daily ones with the shift of a training or
  /// rest day in the kcal and the carbohydrates (4 kcal a gram, kept as a
  /// fraction so kcal and grams stay the same; only the screen rounds).

  DayTargetsProvider call(int day) =>
      DayTargetsProvider._(argument: day, from: this);

  @override
  String toString() => r'dayTargetsProvider';
}

/// The water of [day], in ml (DECISIONS 332).

@ProviderFor(dayWater)
final dayWaterProvider = DayWaterFamily._();

/// The water of [day], in ml (DECISIONS 332).

final class DayWaterProvider
    extends $FunctionalProvider<AsyncValue<int>, int, Stream<int>>
    with $FutureModifier<int>, $StreamProvider<int> {
  /// The water of [day], in ml (DECISIONS 332).
  DayWaterProvider._({
    required DayWaterFamily super.from,
    required int super.argument,
  }) : super(
         retry: null,
         name: r'dayWaterProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$dayWaterHash();

  @override
  String toString() {
    return r'dayWaterProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<int> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<int> create(Ref ref) {
    final argument = this.argument as int;
    return dayWater(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is DayWaterProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$dayWaterHash() => r'4ba8e8f9feca3d986b29b3351c47855fea6ccbdf';

/// The water of [day], in ml (DECISIONS 332).

final class DayWaterFamily extends $Family
    with $FunctionalFamilyOverride<Stream<int>, int> {
  DayWaterFamily._()
    : super(
        retry: null,
        name: r'dayWaterProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The water of [day], in ml (DECISIONS 332).

  DayWaterProvider call(int day) =>
      DayWaterProvider._(argument: day, from: this);

  @override
  String toString() => r'dayWaterProvider';
}

/// The reminder to log, planned against the open database (DECISIONS 333).

@ProviderFor(nutritionReminders)
final nutritionRemindersProvider = NutritionRemindersProvider._();

/// The reminder to log, planned against the open database (DECISIONS 333).

final class NutritionRemindersProvider
    extends
        $FunctionalProvider<
          NutritionReminders,
          NutritionReminders,
          NutritionReminders
        >
    with $Provider<NutritionReminders> {
  /// The reminder to log, planned against the open database (DECISIONS 333).
  NutritionRemindersProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'nutritionRemindersProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$nutritionRemindersHash();

  @$internal
  @override
  $ProviderElement<NutritionReminders> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  NutritionReminders create(Ref ref) {
    return nutritionReminders(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NutritionReminders value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NutritionReminders>(value),
    );
  }
}

String _$nutritionRemindersHash() =>
    r'a3759dd86753825a43eaf440472099a9e4c0fc05';

/// The days of the reminder's window that have an entry, as one string
/// that changes when one of them gets its first or loses its last.

@ProviderFor(reminderDaysLogged)
final reminderDaysLoggedProvider = ReminderDaysLoggedProvider._();

/// The days of the reminder's window that have an entry, as one string
/// that changes when one of them gets its first or loses its last.

final class ReminderDaysLoggedProvider
    extends $FunctionalProvider<AsyncValue<String>, String, Stream<String>>
    with $FutureModifier<String>, $StreamProvider<String> {
  /// The days of the reminder's window that have an entry, as one string
  /// that changes when one of them gets its first or loses its last.
  ReminderDaysLoggedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reminderDaysLoggedProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reminderDaysLoggedHash();

  @$internal
  @override
  $StreamProviderElement<String> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<String> create(Ref ref) {
    return reminderDaysLogged(ref);
  }
}

String _$reminderDaysLoggedHash() =>
    r'223ea5cdb73469e24507706b30e2b90b0af06a78';

/// Everything the reminder depends on, as one value: the app plans it anew
/// whenever this changes - a setting, the day, or the first or last entry
/// of a day it is planned for, also by copying or Zet terug.

@ProviderFor(nutritionReminderKey)
final nutritionReminderKeyProvider = NutritionReminderKeyProvider._();

/// Everything the reminder depends on, as one value: the app plans it anew
/// whenever this changes - a setting, the day, or the first or last entry
/// of a day it is planned for, also by copying or Zet terug.

final class NutritionReminderKeyProvider
    extends $FunctionalProvider<String, String, String>
    with $Provider<String> {
  /// Everything the reminder depends on, as one value: the app plans it anew
  /// whenever this changes - a setting, the day, or the first or last entry
  /// of a day it is planned for, also by copying or Zet terug.
  NutritionReminderKeyProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'nutritionReminderKeyProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$nutritionReminderKeyHash();

  @$internal
  @override
  $ProviderElement<String> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String create(Ref ref) {
    return nutritionReminderKey(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String>(value),
    );
  }
}

String _$nutritionReminderKeyHash() =>
    r'6d524283e2167cfd2a4c65ac65c92f8c999b4506';

/// The protein logged on the training day a workout began in - the day it
/// counts for everywhere - after it ended; times in ms; null with
/// nutrition off (DECISIONS 331).

@ProviderFor(proteinSinceWorkout)
final proteinSinceWorkoutProvider = ProteinSinceWorkoutFamily._();

/// The protein logged on the training day a workout began in - the day it
/// counts for everywhere - after it ended; times in ms; null with
/// nutrition off (DECISIONS 331).

final class ProteinSinceWorkoutProvider
    extends
        $FunctionalProvider<
          AsyncValue<({int entries, int missing, double protein})?>,
          ({int entries, int missing, double protein})?,
          FutureOr<({int entries, int missing, double protein})?>
        >
    with
        $FutureModifier<({int entries, int missing, double protein})?>,
        $FutureProvider<({int entries, int missing, double protein})?> {
  /// The protein logged on the training day a workout began in - the day it
  /// counts for everywhere - after it ended; times in ms; null with
  /// nutrition off (DECISIONS 331).
  ProteinSinceWorkoutProvider._({
    required ProteinSinceWorkoutFamily super.from,
    required (int, int) super.argument,
  }) : super(
         retry: null,
         name: r'proteinSinceWorkoutProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$proteinSinceWorkoutHash();

  @override
  String toString() {
    return r'proteinSinceWorkoutProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<({int entries, int missing, double protein})?>
  $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<({int entries, int missing, double protein})?> create(Ref ref) {
    final argument = this.argument as (int, int);
    return proteinSinceWorkout(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is ProteinSinceWorkoutProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$proteinSinceWorkoutHash() =>
    r'57aeeaec51db38df49e3311176b9cf899d588321';

/// The protein logged on the training day a workout began in - the day it
/// counts for everywhere - after it ended; times in ms; null with
/// nutrition off (DECISIONS 331).

final class ProteinSinceWorkoutFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<({int entries, int missing, double protein})?>,
          (int, int)
        > {
  ProteinSinceWorkoutFamily._()
    : super(
        retry: null,
        name: r'proteinSinceWorkoutProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The protein logged on the training day a workout began in - the day it
  /// counts for everywhere - after it ended; times in ms; null with
  /// nutrition off (DECISIONS 331).

  ProteinSinceWorkoutProvider call(int startedAt, int endedAt) =>
      ProteinSinceWorkoutProvider._(argument: (startedAt, endedAt), from: this);

  @override
  String toString() => r'proteinSinceWorkoutProvider';
}
