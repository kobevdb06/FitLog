// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cardio_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The machines of your gym, as you set them up.

@ProviderFor(cardioMachines)
final cardioMachinesProvider = CardioMachinesProvider._();

/// The machines of your gym, as you set them up.

final class CardioMachinesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<CardioMachine>>,
          List<CardioMachine>,
          Stream<List<CardioMachine>>
        >
    with
        $FutureModifier<List<CardioMachine>>,
        $StreamProvider<List<CardioMachine>> {
  /// The machines of your gym, as you set them up.
  CardioMachinesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'cardioMachinesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$cardioMachinesHash();

  @$internal
  @override
  $StreamProviderElement<List<CardioMachine>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<CardioMachine>> create(Ref ref) {
    return cardioMachines(ref);
  }
}

String _$cardioMachinesHash() => r'a3b74cc97c80233f88a521a548b37e3552512d47';

@ProviderFor(cardioMachine)
final cardioMachineProvider = CardioMachineFamily._();

final class CardioMachineProvider
    extends
        $FunctionalProvider<
          AsyncValue<CardioMachine?>,
          CardioMachine?,
          Stream<CardioMachine?>
        >
    with $FutureModifier<CardioMachine?>, $StreamProvider<CardioMachine?> {
  CardioMachineProvider._({
    required CardioMachineFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'cardioMachineProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$cardioMachineHash();

  @override
  String toString() {
    return r'cardioMachineProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<CardioMachine?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<CardioMachine?> create(Ref ref) {
    final argument = this.argument as String;
    return cardioMachine(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is CardioMachineProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$cardioMachineHash() => r'c1ab41c106802370fe4d9313222188b80fb80045';

final class CardioMachineFamily extends $Family
    with $FunctionalFamilyOverride<Stream<CardioMachine?>, String> {
  CardioMachineFamily._()
    : super(
        retry: null,
        name: r'cardioMachineProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  CardioMachineProvider call(String id) =>
      CardioMachineProvider._(argument: id, from: this);

  @override
  String toString() => r'cardioMachineProvider';
}

/// The session on a machine that is going on, or null.

@ProviderFor(runningCardio)
final runningCardioProvider = RunningCardioProvider._();

/// The session on a machine that is going on, or null.

final class RunningCardioProvider
    extends
        $FunctionalProvider<
          AsyncValue<CardioDetail?>,
          CardioDetail?,
          Stream<CardioDetail?>
        >
    with $FutureModifier<CardioDetail?>, $StreamProvider<CardioDetail?> {
  /// The session on a machine that is going on, or null.
  RunningCardioProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'runningCardioProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$runningCardioHash();

  @$internal
  @override
  $StreamProviderElement<CardioDetail?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<CardioDetail?> create(Ref ref) {
    return runningCardio(ref);
  }
}

String _$runningCardioHash() => r'377acdf5ce375521bdeda3822258c5428cfd8745';

@ProviderFor(cardioSession)
final cardioSessionProvider = CardioSessionFamily._();

final class CardioSessionProvider
    extends
        $FunctionalProvider<
          AsyncValue<CardioDetail?>,
          CardioDetail?,
          Stream<CardioDetail?>
        >
    with $FutureModifier<CardioDetail?>, $StreamProvider<CardioDetail?> {
  CardioSessionProvider._({
    required CardioSessionFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'cardioSessionProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$cardioSessionHash();

  @override
  String toString() {
    return r'cardioSessionProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<CardioDetail?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<CardioDetail?> create(Ref ref) {
    final argument = this.argument as String;
    return cardioSession(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is CardioSessionProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$cardioSessionHash() => r'11d5ce2ea369c4a3a3bcc8b6e26df4ce6bda88d9';

final class CardioSessionFamily extends $Family
    with $FunctionalFamilyOverride<Stream<CardioDetail?>, String> {
  CardioSessionFamily._()
    : super(
        retry: null,
        name: r'cardioSessionProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  CardioSessionProvider call(String id) =>
      CardioSessionProvider._(argument: id, from: this);

  @override
  String toString() => r'cardioSessionProvider';
}

/// Everything done on one machine, the newest first.

@ProviderFor(machineSessions)
final machineSessionsProvider = MachineSessionsFamily._();

/// Everything done on one machine, the newest first.

final class MachineSessionsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<CardioDetail>>,
          List<CardioDetail>,
          Stream<List<CardioDetail>>
        >
    with
        $FutureModifier<List<CardioDetail>>,
        $StreamProvider<List<CardioDetail>> {
  /// Everything done on one machine, the newest first.
  MachineSessionsProvider._({
    required MachineSessionsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'machineSessionsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$machineSessionsHash();

  @override
  String toString() {
    return r'machineSessionsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<CardioDetail>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<CardioDetail>> create(Ref ref) {
    final argument = this.argument as String;
    return machineSessions(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is MachineSessionsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$machineSessionsHash() => r'44593ba00923fcbecf30fa95a66e950bd0a404a7';

/// Everything done on one machine, the newest first.

final class MachineSessionsFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<CardioDetail>>, String> {
  MachineSessionsFamily._()
    : super(
        retry: null,
        name: r'machineSessionsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Everything done on one machine, the newest first.

  MachineSessionsProvider call(String machineId) =>
      MachineSessionsProvider._(argument: machineId, from: this);

  @override
  String toString() => r'machineSessionsProvider';
}

/// Everything done, the newest first.

@ProviderFor(finishedCardio)
final finishedCardioProvider = FinishedCardioProvider._();

/// Everything done, the newest first.

final class FinishedCardioProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<CardioDetail>>,
          List<CardioDetail>,
          Stream<List<CardioDetail>>
        >
    with
        $FutureModifier<List<CardioDetail>>,
        $StreamProvider<List<CardioDetail>> {
  /// Everything done, the newest first.
  FinishedCardioProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'finishedCardioProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$finishedCardioHash();

  @$internal
  @override
  $StreamProviderElement<List<CardioDetail>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<CardioDetail>> create(Ref ref) {
    return finishedCardio(ref);
  }
}

String _$finishedCardioHash() => r'4ccc3ac7a6269d2cee06282cb281163ce0b90f3b';
