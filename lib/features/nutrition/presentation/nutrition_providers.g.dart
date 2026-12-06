// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'nutrition_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether nutrition is switched on; off while the settings load, so
/// nothing of it flashes into view (DECISIONS 320).

@ProviderFor(nutritionEnabled)
final nutritionEnabledProvider = NutritionEnabledProvider._();

/// Whether nutrition is switched on; off while the settings load, so
/// nothing of it flashes into view (DECISIONS 320).

final class NutritionEnabledProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether nutrition is switched on; off while the settings load, so
  /// nothing of it flashes into view (DECISIONS 320).
  NutritionEnabledProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'nutritionEnabledProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$nutritionEnabledHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return nutritionEnabled(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$nutritionEnabledHash() => r'48ad7573c68a404e05778e107e8e96eef84378a2';

/// Today, as the training day that turns at four.

@ProviderFor(nutritionToday)
final nutritionTodayProvider = NutritionTodayProvider._();

/// Today, as the training day that turns at four.

final class NutritionTodayProvider extends $FunctionalProvider<int, int, int>
    with $Provider<int> {
  /// Today, as the training day that turns at four.
  NutritionTodayProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'nutritionTodayProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$nutritionTodayHash();

  @$internal
  @override
  $ProviderElement<int> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  int create(Ref ref) {
    return nutritionToday(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$nutritionTodayHash() => r'dd2447132ed2fc01d25f639a8181f2d878b4b957';

/// What you ate on [day], in the order you logged it.

@ProviderFor(dayEntries)
final dayEntriesProvider = DayEntriesFamily._();

/// What you ate on [day], in the order you logged it.

final class DayEntriesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<FoodEntryRow>>,
          List<FoodEntryRow>,
          Stream<List<FoodEntryRow>>
        >
    with
        $FutureModifier<List<FoodEntryRow>>,
        $StreamProvider<List<FoodEntryRow>> {
  /// What you ate on [day], in the order you logged it.
  DayEntriesProvider._({
    required DayEntriesFamily super.from,
    required int super.argument,
  }) : super(
         retry: null,
         name: r'dayEntriesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$dayEntriesHash();

  @override
  String toString() {
    return r'dayEntriesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<FoodEntryRow>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<FoodEntryRow>> create(Ref ref) {
    final argument = this.argument as int;
    return dayEntries(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is DayEntriesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$dayEntriesHash() => r'08fa6f2e078862456a1f9cae7012b65caa3aa605';

/// What you ate on [day], in the order you logged it.

final class DayEntriesFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<FoodEntryRow>>, int> {
  DayEntriesFamily._()
    : super(
        retry: null,
        name: r'dayEntriesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What you ate on [day], in the order you logged it.

  DayEntriesProvider call(int day) =>
      DayEntriesProvider._(argument: day, from: this);

  @override
  String toString() => r'dayEntriesProvider';
}

/// What [day] adds up to.

@ProviderFor(dayTotals)
final dayTotalsProvider = DayTotalsFamily._();

/// What [day] adds up to.

final class DayTotalsProvider
    extends
        $FunctionalProvider<NutritionTotals, NutritionTotals, NutritionTotals>
    with $Provider<NutritionTotals> {
  /// What [day] adds up to.
  DayTotalsProvider._({
    required DayTotalsFamily super.from,
    required int super.argument,
  }) : super(
         retry: null,
         name: r'dayTotalsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$dayTotalsHash();

  @override
  String toString() {
    return r'dayTotalsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<NutritionTotals> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  NutritionTotals create(Ref ref) {
    final argument = this.argument as int;
    return dayTotals(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NutritionTotals value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NutritionTotals>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DayTotalsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$dayTotalsHash() => r'43b049ea8147d4b55992f935b1ba98bfba18982c';

/// What [day] adds up to.

final class DayTotalsFamily extends $Family
    with $FunctionalFamilyOverride<NutritionTotals, int> {
  DayTotalsFamily._()
    : super(
        retry: null,
        name: r'dayTotalsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What [day] adds up to.

  DayTotalsProvider call(int day) =>
      DayTotalsProvider._(argument: day, from: this);

  @override
  String toString() => r'dayTotalsProvider';
}

/// Whether anything was ever logged: the first entry asks "Ook op Start?".

@ProviderFor(nutritionHasEntries)
final nutritionHasEntriesProvider = NutritionHasEntriesProvider._();

/// Whether anything was ever logged: the first entry asks "Ook op Start?".

final class NutritionHasEntriesProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  /// Whether anything was ever logged: the first entry asks "Ook op Start?".
  NutritionHasEntriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'nutritionHasEntriesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$nutritionHasEntriesHash();

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    return nutritionHasEntries(ref);
  }
}

String _$nutritionHasEntriesHash() =>
    r'b3edca09d592257fc35440690b608cf530743f43';

@ProviderFor(recentFoods)
final recentFoodsProvider = RecentFoodsProvider._();

final class RecentFoodsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<FoodRow>>,
          List<FoodRow>,
          Stream<List<FoodRow>>
        >
    with $FutureModifier<List<FoodRow>>, $StreamProvider<List<FoodRow>> {
  RecentFoodsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recentFoodsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recentFoodsHash();

  @$internal
  @override
  $StreamProviderElement<List<FoodRow>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<FoodRow>> create(Ref ref) {
    return recentFoods(ref);
  }
}

String _$recentFoodsHash() => r'46f543863a8c999f96aa652c7d3cd3bdd71d47f8';

/// Every food that is not archived, by name.

@ProviderFor(ownFoods)
final ownFoodsProvider = OwnFoodsProvider._();

/// Every food that is not archived, by name.

final class OwnFoodsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<FoodRow>>,
          List<FoodRow>,
          Stream<List<FoodRow>>
        >
    with $FutureModifier<List<FoodRow>>, $StreamProvider<List<FoodRow>> {
  /// Every food that is not archived, by name.
  OwnFoodsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'ownFoodsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$ownFoodsHash();

  @$internal
  @override
  $StreamProviderElement<List<FoodRow>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<FoodRow>> create(Ref ref) {
    return ownFoods(ref);
  }
}

String _$ownFoodsHash() => r'413feca760ab874c205d9121e306d3ab91dde21f';

/// The base list, by name.

@ProviderFor(baseFoods)
final baseFoodsProvider = BaseFoodsProvider._();

/// The base list, by name.

final class BaseFoodsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<FoodRow>>,
          List<FoodRow>,
          Stream<List<FoodRow>>
        >
    with $FutureModifier<List<FoodRow>>, $StreamProvider<List<FoodRow>> {
  /// The base list, by name.
  BaseFoodsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'baseFoodsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$baseFoodsHash();

  @$internal
  @override
  $StreamProviderElement<List<FoodRow>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<FoodRow>> create(Ref ref) {
    return baseFoods(ref);
  }
}

String _$baseFoodsHash() => r'e0e3324a9a2190bd38e6bab9191898f42f2a6ede';

@ProviderFor(favoriteFoods)
final favoriteFoodsProvider = FavoriteFoodsProvider._();

final class FavoriteFoodsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<FoodRow>>,
          List<FoodRow>,
          Stream<List<FoodRow>>
        >
    with $FutureModifier<List<FoodRow>>, $StreamProvider<List<FoodRow>> {
  FavoriteFoodsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'favoriteFoodsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$favoriteFoodsHash();

  @$internal
  @override
  $StreamProviderElement<List<FoodRow>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<FoodRow>> create(Ref ref) {
    return favoriteFoods(ref);
  }
}

String _$favoriteFoodsHash() => r'dc933ee36f96cd403a700f67dc852aba953b4342';

@ProviderFor(nutritionTargets)
final nutritionTargetsProvider = NutritionTargetsProvider._();

final class NutritionTargetsProvider
    extends
        $FunctionalProvider<
          NutritionTargets,
          NutritionTargets,
          NutritionTargets
        >
    with $Provider<NutritionTargets> {
  NutritionTargetsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'nutritionTargetsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$nutritionTargetsHash();

  @$internal
  @override
  $ProviderElement<NutritionTargets> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  NutritionTargets create(Ref ref) {
    return nutritionTargets(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NutritionTargets value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NutritionTargets>(value),
    );
  }
}

String _$nutritionTargetsHash() => r'40fba05ebc78092ed4c4a0b2d60a8786532c8d99';

/// Changes whenever a workout, a weighing or a step count does, so the
/// burn follows them while Vandaag is open.

@ProviderFor(burnInputs)
final burnInputsProvider = BurnInputsProvider._();

/// Changes whenever a workout, a weighing or a step count does, so the
/// burn follows them while Vandaag is open.

final class BurnInputsProvider
    extends $FunctionalProvider<AsyncValue<int>, int, Stream<int>>
    with $FutureModifier<int>, $StreamProvider<int> {
  /// Changes whenever a workout, a weighing or a step count does, so the
  /// burn follows them while Vandaag is open.
  BurnInputsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'burnInputsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$burnInputsHash();

  @$internal
  @override
  $StreamProviderElement<int> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<int> create(Ref ref) {
    return burnInputs(ref);
  }
}

String _$burnInputsHash() => r'ad2623469dd4e930d8a17e78c109458167de8116';

/// The burn of [day], `yyyymmdd`, or why there is none (DECISIONS 326).

@ProviderFor(dayBurn)
final dayBurnProvider = DayBurnFamily._();

/// The burn of [day], `yyyymmdd`, or why there is none (DECISIONS 326).

final class DayBurnProvider
    extends $FunctionalProvider<AsyncValue<DayBurn>, DayBurn, FutureOr<DayBurn>>
    with $FutureModifier<DayBurn>, $FutureProvider<DayBurn> {
  /// The burn of [day], `yyyymmdd`, or why there is none (DECISIONS 326).
  DayBurnProvider._({
    required DayBurnFamily super.from,
    required int super.argument,
  }) : super(
         retry: null,
         name: r'dayBurnProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$dayBurnHash();

  @override
  String toString() {
    return r'dayBurnProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<DayBurn> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<DayBurn> create(Ref ref) {
    final argument = this.argument as int;
    return dayBurn(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is DayBurnProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$dayBurnHash() => r'a6e0e2044e183f7ea947c52ade2e3d60013689f0';

/// The burn of [day], `yyyymmdd`, or why there is none (DECISIONS 326).

final class DayBurnFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<DayBurn>, int> {
  DayBurnFamily._()
    : super(
        retry: null,
        name: r'dayBurnProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The burn of [day], `yyyymmdd`, or why there is none (DECISIONS 326).

  DayBurnProvider call(int day) => DayBurnProvider._(argument: day, from: this);

  @override
  String toString() => r'dayBurnProvider';
}

/// The days of the month of [month] (any day in it) that have an entry, for
/// the dots in the calendar.

@ProviderFor(loggedDays)
final loggedDaysProvider = LoggedDaysFamily._();

/// The days of the month of [month] (any day in it) that have an entry, for
/// the dots in the calendar.

final class LoggedDaysProvider
    extends
        $FunctionalProvider<AsyncValue<Set<int>>, Set<int>, FutureOr<Set<int>>>
    with $FutureModifier<Set<int>>, $FutureProvider<Set<int>> {
  /// The days of the month of [month] (any day in it) that have an entry, for
  /// the dots in the calendar.
  LoggedDaysProvider._({
    required LoggedDaysFamily super.from,
    required int super.argument,
  }) : super(
         retry: null,
         name: r'loggedDaysProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$loggedDaysHash();

  @override
  String toString() {
    return r'loggedDaysProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Set<int>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Set<int>> create(Ref ref) {
    final argument = this.argument as int;
    return loggedDays(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is LoggedDaysProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$loggedDaysHash() => r'7cf354b4a7b89100ea9c775b018e3ad85c188948';

/// The days of the month of [month] (any day in it) that have an entry, for
/// the dots in the calendar.

final class LoggedDaysFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Set<int>>, int> {
  LoggedDaysFamily._()
    : super(
        retry: null,
        name: r'loggedDaysProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The days of the month of [month] (any day in it) that have an entry, for
  /// the dots in the calendar.

  LoggedDaysProvider call(int month) =>
      LoggedDaysProvider._(argument: month, from: this);

  @override
  String toString() => r'loggedDaysProvider';
}

/// Whether the intake should open by itself: nutrition on, not done, and no
/// target yet (DECISIONS 327).

@ProviderFor(intakeDue)
final intakeDueProvider = IntakeDueProvider._();

/// Whether the intake should open by itself: nutrition on, not done, and no
/// target yet (DECISIONS 327).

final class IntakeDueProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether the intake should open by itself: nutrition on, not done, and no
  /// target yet (DECISIONS 327).
  IntakeDueProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'intakeDueProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$intakeDueHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return intakeDue(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$intakeDueHash() => r'96fbd92f1a61a7b4a44e84e7f995c9a374c7ea81';
