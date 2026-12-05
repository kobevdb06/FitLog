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
