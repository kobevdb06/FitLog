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

String _$dayShiftHash() => r'e6a1d3cc96cba31d5cb331b957acb731d1a07428';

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

/// The targets of [day]: the daily ones with the shift of a training or
/// rest day in the kcal and the carbohydrates (4 kcal a gram).

@ProviderFor(dayTargets)
final dayTargetsProvider = DayTargetsFamily._();

/// The targets of [day]: the daily ones with the shift of a training or
/// rest day in the kcal and the carbohydrates (4 kcal a gram).

final class DayTargetsProvider
    extends
        $FunctionalProvider<
          NutritionTargets,
          NutritionTargets,
          NutritionTargets
        >
    with $Provider<NutritionTargets> {
  /// The targets of [day]: the daily ones with the shift of a training or
  /// rest day in the kcal and the carbohydrates (4 kcal a gram).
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

String _$dayTargetsHash() => r'8a75074197056b19e342f82db2b1e7b813f576e6';

/// The targets of [day]: the daily ones with the shift of a training or
/// rest day in the kcal and the carbohydrates (4 kcal a gram).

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
  /// rest day in the kcal and the carbohydrates (4 kcal a gram).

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

/// Whether today has an entry, as it changes.

@ProviderFor(todayLogged)
final todayLoggedProvider = TodayLoggedProvider._();

/// Whether today has an entry, as it changes.

final class TodayLoggedProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  /// Whether today has an entry, as it changes.
  TodayLoggedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'todayLoggedProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$todayLoggedHash();

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    return todayLogged(ref);
  }
}

String _$todayLoggedHash() => r'6acc5624f9d3f071ea96f58ff55014b5f188d623';

/// Everything the reminder depends on, as one value: the app plans it anew
/// whenever this changes - a setting, the day, or today's first or last
/// entry, also by copying or Zet terug.

@ProviderFor(nutritionReminderKey)
final nutritionReminderKeyProvider = NutritionReminderKeyProvider._();

/// Everything the reminder depends on, as one value: the app plans it anew
/// whenever this changes - a setting, the day, or today's first or last
/// entry, also by copying or Zet terug.

final class NutritionReminderKeyProvider
    extends $FunctionalProvider<String, String, String>
    with $Provider<String> {
  /// Everything the reminder depends on, as one value: the app plans it anew
  /// whenever this changes - a setting, the day, or today's first or last
  /// entry, also by copying or Zet terug.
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
    r'99f31ac7abac1c7d767cc30f3fd29143e9d5dca5';

/// The protein logged on the training day of a workout after it ended,
/// [endedAt] in ms; null with nutrition off (DECISIONS 331).

@ProviderFor(proteinSinceWorkout)
final proteinSinceWorkoutProvider = ProteinSinceWorkoutFamily._();

/// The protein logged on the training day of a workout after it ended,
/// [endedAt] in ms; null with nutrition off (DECISIONS 331).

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
  /// The protein logged on the training day of a workout after it ended,
  /// [endedAt] in ms; null with nutrition off (DECISIONS 331).
  ProteinSinceWorkoutProvider._({
    required ProteinSinceWorkoutFamily super.from,
    required int super.argument,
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
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<({int entries, int missing, double protein})?>
  $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<({int entries, int missing, double protein})?> create(Ref ref) {
    final argument = this.argument as int;
    return proteinSinceWorkout(ref, argument);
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
    r'be7666bcf1ee7667f2c358edd949179b5ef69091';

/// The protein logged on the training day of a workout after it ended,
/// [endedAt] in ms; null with nutrition off (DECISIONS 331).

final class ProteinSinceWorkoutFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<({int entries, int missing, double protein})?>,
          int
        > {
  ProteinSinceWorkoutFamily._()
    : super(
        retry: null,
        name: r'proteinSinceWorkoutProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The protein logged on the training day of a workout after it ended,
  /// [endedAt] in ms; null with nutrition off (DECISIONS 331).

  ProteinSinceWorkoutProvider call(int endedAt) =>
      ProteinSinceWorkoutProvider._(argument: endedAt, from: this);

  @override
  String toString() => r'proteinSinceWorkoutProvider';
}
