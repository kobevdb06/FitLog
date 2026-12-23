// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pr_attempt_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(prBaseline)
final prBaselineProvider = PrBaselineFamily._();

final class PrBaselineProvider
    extends
        $FunctionalProvider<
          AsyncValue<PrBaseline>,
          PrBaseline,
          FutureOr<PrBaseline>
        >
    with $FutureModifier<PrBaseline>, $FutureProvider<PrBaseline> {
  PrBaselineProvider._({
    required PrBaselineFamily super.from,
    required (String, {double pulley}) super.argument,
  }) : super(
         retry: null,
         name: r'prBaselineProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$prBaselineHash();

  @override
  String toString() {
    return r'prBaselineProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<PrBaseline> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<PrBaseline> create(Ref ref) {
    final argument = this.argument as (String, {double pulley});
    return prBaseline(ref, argument.$1, pulley: argument.pulley);
  }

  @override
  bool operator ==(Object other) {
    return other is PrBaselineProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$prBaselineHash() => r'dcd8112f0d2efc4283400ad16383c64b42434a32';

final class PrBaselineFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<PrBaseline>,
          (String, {double pulley})
        > {
  PrBaselineFamily._()
    : super(
        retry: null,
        name: r'prBaselineProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  PrBaselineProvider call(String exerciseId, {double pulley = 1.0}) =>
      PrBaselineProvider._(argument: (exerciseId, pulley: pulley), from: this);

  @override
  String toString() => r'prBaselineProvider';
}

/// The heaviest weight that went up for the exercise of the attempt [setId],
/// that attempt itself left out: what it has to beat.

@ProviderFor(attemptRecord)
final attemptRecordProvider = AttemptRecordFamily._();

/// The heaviest weight that went up for the exercise of the attempt [setId],
/// that attempt itself left out: what it has to beat.

final class AttemptRecordProvider
    extends $FunctionalProvider<AsyncValue<double?>, double?, Stream<double?>>
    with $FutureModifier<double?>, $StreamProvider<double?> {
  /// The heaviest weight that went up for the exercise of the attempt [setId],
  /// that attempt itself left out: what it has to beat.
  AttemptRecordProvider._({
    required AttemptRecordFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'attemptRecordProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$attemptRecordHash();

  @override
  String toString() {
    return r'attemptRecordProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<double?> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<double?> create(Ref ref) {
    final argument = this.argument as String;
    return attemptRecord(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is AttemptRecordProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$attemptRecordHash() => r'c2b2b7a9ee5ebdcac25b4fcd981ee606ec1d7a59';

/// The heaviest weight that went up for the exercise of the attempt [setId],
/// that attempt itself left out: what it has to beat.

final class AttemptRecordFamily extends $Family
    with $FunctionalFamilyOverride<Stream<double?>, String> {
  AttemptRecordFamily._()
    : super(
        retry: null,
        name: r'attemptRecordProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The heaviest weight that went up for the exercise of the attempt [setId],
  /// that attempt itself left out: what it has to beat.

  AttemptRecordProvider call(String setId) =>
      AttemptRecordProvider._(argument: setId, from: this);

  @override
  String toString() => r'attemptRecordProvider';
}

@ProviderFor(prAttemptActions)
final prAttemptActionsProvider = PrAttemptActionsProvider._();

final class PrAttemptActionsProvider
    extends
        $FunctionalProvider<
          PrAttemptActions,
          PrAttemptActions,
          PrAttemptActions
        >
    with $Provider<PrAttemptActions> {
  PrAttemptActionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'prAttemptActionsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$prAttemptActionsHash();

  @$internal
  @override
  $ProviderElement<PrAttemptActions> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PrAttemptActions create(Ref ref) {
    return prAttemptActions(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PrAttemptActions value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PrAttemptActions>(value),
    );
  }
}

String _$prAttemptActionsHash() => r'16c23d36f0d4cb155f879bf5f79075b3fcee646c';
