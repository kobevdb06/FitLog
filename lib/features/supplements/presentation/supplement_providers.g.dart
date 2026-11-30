// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'supplement_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(supplementRows)
final supplementRowsProvider = SupplementRowsProvider._();

final class SupplementRowsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<SupplementRow>>,
          List<SupplementRow>,
          Stream<List<SupplementRow>>
        >
    with
        $FutureModifier<List<SupplementRow>>,
        $StreamProvider<List<SupplementRow>> {
  SupplementRowsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'supplementRowsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$supplementRowsHash();

  @$internal
  @override
  $StreamProviderElement<List<SupplementRow>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<SupplementRow>> create(Ref ref) {
    return supplementRows(ref);
  }
}

String _$supplementRowsHash() => r'61d09a272fe171334e7f49bd031e971b7f497131';

@ProviderFor(supplementMomentRows)
final supplementMomentRowsProvider = SupplementMomentRowsProvider._();

final class SupplementMomentRowsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<SupplementMomentRow>>,
          List<SupplementMomentRow>,
          Stream<List<SupplementMomentRow>>
        >
    with
        $FutureModifier<List<SupplementMomentRow>>,
        $StreamProvider<List<SupplementMomentRow>> {
  SupplementMomentRowsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'supplementMomentRowsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$supplementMomentRowsHash();

  @$internal
  @override
  $StreamProviderElement<List<SupplementMomentRow>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<SupplementMomentRow>> create(Ref ref) {
    return supplementMomentRows(ref);
  }
}

String _$supplementMomentRowsHash() =>
    r'e3c2184f1a626666c017de64c906f535e98e89c7';

/// Your supplements with their moments, in your order.

@ProviderFor(supplements)
final supplementsProvider = SupplementsProvider._();

/// Your supplements with their moments, in your order.

final class SupplementsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Supplement>>,
          List<Supplement>,
          FutureOr<List<Supplement>>
        >
    with $FutureModifier<List<Supplement>>, $FutureProvider<List<Supplement>> {
  /// Your supplements with their moments, in your order.
  SupplementsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'supplementsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$supplementsHash();

  @$internal
  @override
  $FutureProviderElement<List<Supplement>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<Supplement>> create(Ref ref) {
    return supplements(ref);
  }
}

String _$supplementsHash() => r'ddbd4c8dbde7011e81ba01a4ec482c3ec043845b';

@ProviderFor(supplement)
final supplementProvider = SupplementFamily._();

final class SupplementProvider
    extends
        $FunctionalProvider<
          AsyncValue<Supplement?>,
          Supplement?,
          FutureOr<Supplement?>
        >
    with $FutureModifier<Supplement?>, $FutureProvider<Supplement?> {
  SupplementProvider._({
    required SupplementFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'supplementProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$supplementHash();

  @override
  String toString() {
    return r'supplementProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Supplement?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Supplement?> create(Ref ref) {
    final argument = this.argument as String;
    return supplement(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is SupplementProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$supplementHash() => r'17eb4ecf55b55b09b7c3587cd637a4c9668d72f5';

final class SupplementFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Supplement?>, String> {
  SupplementFamily._()
    : super(
        retry: null,
        name: r'supplementProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  SupplementProvider call(String id) =>
      SupplementProvider._(argument: id, from: this);

  @override
  String toString() => r'supplementProvider';
}

/// The training days you worked out on, the last sixty: when the doses
/// after a workout are due. A workout still running counts.

@ProviderFor(trainedDays)
final trainedDaysProvider = TrainedDaysProvider._();

/// The training days you worked out on, the last sixty: when the doses
/// after a workout are due. A workout still running counts.

final class TrainedDaysProvider
    extends
        $FunctionalProvider<AsyncValue<Set<int>>, Set<int>, Stream<Set<int>>>
    with $FutureModifier<Set<int>>, $StreamProvider<Set<int>> {
  /// The training days you worked out on, the last sixty: when the doses
  /// after a workout are due. A workout still running counts.
  TrainedDaysProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'trainedDaysProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$trainedDaysHash();

  @$internal
  @override
  $StreamProviderElement<Set<int>> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<Set<int>> create(Ref ref) {
    return trainedDays(ref);
  }
}

String _$trainedDaysHash() => r'f65d1a05587b015a5faa0615a029049251c5d668';

/// The intakes of the last [kFaithDays] training days, today included.

@ProviderFor(recentIntakes)
final recentIntakesProvider = RecentIntakesProvider._();

/// The intakes of the last [kFaithDays] training days, today included.

final class RecentIntakesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<SupplementIntakeRow>>,
          List<SupplementIntakeRow>,
          Stream<List<SupplementIntakeRow>>
        >
    with
        $FutureModifier<List<SupplementIntakeRow>>,
        $StreamProvider<List<SupplementIntakeRow>> {
  /// The intakes of the last [kFaithDays] training days, today included.
  RecentIntakesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recentIntakesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recentIntakesHash();

  @$internal
  @override
  $StreamProviderElement<List<SupplementIntakeRow>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<SupplementIntakeRow>> create(Ref ref) {
    return recentIntakes(ref);
  }
}

String _$recentIntakesHash() => r'8df8d569e0e937b28c72b4816fb5ba10464c5b9b';

/// Today's doses, by moment, in the order of the day.

@ProviderFor(todayDoses)
final todayDosesProvider = TodayDosesProvider._();

/// Today's doses, by moment, in the order of the day.

final class TodayDosesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<DoseGroup>>,
          List<DoseGroup>,
          FutureOr<List<DoseGroup>>
        >
    with $FutureModifier<List<DoseGroup>>, $FutureProvider<List<DoseGroup>> {
  /// Today's doses, by moment, in the order of the day.
  TodayDosesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'todayDosesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$todayDosesHash();

  @$internal
  @override
  $FutureProviderElement<List<DoseGroup>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<DoseGroup>> create(Ref ref) {
    return todayDoses(ref);
  }
}

String _$todayDosesHash() => r'19afea91c3a981bf977ef6bc9b61d1f8c794b070';

/// How often you trained a week, over the last four.

@ProviderFor(workoutsPerWeek)
final workoutsPerWeekProvider = WorkoutsPerWeekProvider._();

/// How often you trained a week, over the last four.

final class WorkoutsPerWeekProvider
    extends $FunctionalProvider<AsyncValue<double>, double, FutureOr<double>>
    with $FutureModifier<double>, $FutureProvider<double> {
  /// How often you trained a week, over the last four.
  WorkoutsPerWeekProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'workoutsPerWeekProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$workoutsPerWeekHash();

  @$internal
  @override
  $FutureProviderElement<double> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<double> create(Ref ref) {
    return workoutsPerWeek(ref);
  }
}

String _$workoutsPerWeekHash() => r'3c7711c96504948f4f701911e2844d80b23d4e35';

/// How faithfully one supplement was taken, the last [kFaithDays] days.

@ProviderFor(faithfulness)
final faithfulnessProvider = FaithfulnessFamily._();

/// How faithfully one supplement was taken, the last [kFaithDays] days.

final class FaithfulnessProvider
    extends
        $FunctionalProvider<
          AsyncValue<Faithfulness?>,
          Faithfulness?,
          FutureOr<Faithfulness?>
        >
    with $FutureModifier<Faithfulness?>, $FutureProvider<Faithfulness?> {
  /// How faithfully one supplement was taken, the last [kFaithDays] days.
  FaithfulnessProvider._({
    required FaithfulnessFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'faithfulnessProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$faithfulnessHash();

  @override
  String toString() {
    return r'faithfulnessProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<Faithfulness?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Faithfulness?> create(Ref ref) {
    final argument = this.argument as String;
    return faithfulness(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is FaithfulnessProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$faithfulnessHash() => r'c1399f3d9090e5e66a33efde3d696b9b78f2f3c9';

/// How faithfully one supplement was taken, the last [kFaithDays] days.

final class FaithfulnessFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<Faithfulness?>, String> {
  FaithfulnessFamily._()
    : super(
        retry: null,
        name: r'faithfulnessProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// How faithfully one supplement was taken, the last [kFaithDays] days.

  FaithfulnessProvider call(String id) =>
      FaithfulnessProvider._(argument: id, from: this);

  @override
  String toString() => r'faithfulnessProvider';
}

/// Every intake of one supplement, the newest first.

@ProviderFor(supplementHistory)
final supplementHistoryProvider = SupplementHistoryFamily._();

/// Every intake of one supplement, the newest first.

final class SupplementHistoryProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<SupplementIntakeRow>>,
          List<SupplementIntakeRow>,
          Stream<List<SupplementIntakeRow>>
        >
    with
        $FutureModifier<List<SupplementIntakeRow>>,
        $StreamProvider<List<SupplementIntakeRow>> {
  /// Every intake of one supplement, the newest first.
  SupplementHistoryProvider._({
    required SupplementHistoryFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'supplementHistoryProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$supplementHistoryHash();

  @override
  String toString() {
    return r'supplementHistoryProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<SupplementIntakeRow>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<SupplementIntakeRow>> create(Ref ref) {
    final argument = this.argument as String;
    return supplementHistory(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is SupplementHistoryProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$supplementHistoryHash() => r'3c17a59d746238d0478f6db1f6d44a03dfaf8264';

/// Every intake of one supplement, the newest first.

final class SupplementHistoryFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<SupplementIntakeRow>>, String> {
  SupplementHistoryFamily._()
    : super(
        retry: null,
        name: r'supplementHistoryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Every intake of one supplement, the newest first.

  SupplementHistoryProvider call(String id) =>
      SupplementHistoryProvider._(argument: id, from: this);

  @override
  String toString() => r'supplementHistoryProvider';
}

/// The reminders, planned against the open database.

@ProviderFor(supplementReminders)
final supplementRemindersProvider = SupplementRemindersProvider._();

/// The reminders, planned against the open database.

final class SupplementRemindersProvider
    extends
        $FunctionalProvider<
          SupplementReminders,
          SupplementReminders,
          SupplementReminders
        >
    with $Provider<SupplementReminders> {
  /// The reminders, planned against the open database.
  SupplementRemindersProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'supplementRemindersProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$supplementRemindersHash();

  @$internal
  @override
  $ProviderElement<SupplementReminders> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SupplementReminders create(Ref ref) {
    return supplementReminders(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SupplementReminders value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SupplementReminders>(value),
    );
  }
}

String _$supplementRemindersHash() =>
    r'0de963c0fa8142a3c6fbd12f4d503376275e85a0';

/// Everything you do to your supplements, and the reminders planned again
/// after it. Kept alive: a closure over a disposed ref is what broke the
/// question after a workout (DECISIONS 309).

@ProviderFor(supplementActions)
final supplementActionsProvider = SupplementActionsProvider._();

/// Everything you do to your supplements, and the reminders planned again
/// after it. Kept alive: a closure over a disposed ref is what broke the
/// question after a workout (DECISIONS 309).

final class SupplementActionsProvider
    extends
        $FunctionalProvider<
          SupplementActions,
          SupplementActions,
          SupplementActions
        >
    with $Provider<SupplementActions> {
  /// Everything you do to your supplements, and the reminders planned again
  /// after it. Kept alive: a closure over a disposed ref is what broke the
  /// question after a workout (DECISIONS 309).
  SupplementActionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'supplementActionsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$supplementActionsHash();

  @$internal
  @override
  $ProviderElement<SupplementActions> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  SupplementActions create(Ref ref) {
    return supplementActions(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SupplementActions value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SupplementActions>(value),
    );
  }
}

String _$supplementActionsHash() => r'4477ce7cd30854d25983bfb2277ada8733eadaab';
