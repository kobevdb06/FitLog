// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'food_lookup_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Makes a [FoodLookup] for one lookup; whoever asks closes it. Here, next
/// to the coach's client, because it lives in the same one network file -
/// and so a test can hand in one that never leaves the machine
/// (DECISIONS 320).

@ProviderFor(foodLookupFactory)
final foodLookupFactoryProvider = FoodLookupFactoryProvider._();

/// Makes a [FoodLookup] for one lookup; whoever asks closes it. Here, next
/// to the coach's client, because it lives in the same one network file -
/// and so a test can hand in one that never leaves the machine
/// (DECISIONS 320).

final class FoodLookupFactoryProvider
    extends
        $FunctionalProvider<
          FoodLookup Function(),
          FoodLookup Function(),
          FoodLookup Function()
        >
    with $Provider<FoodLookup Function()> {
  /// Makes a [FoodLookup] for one lookup; whoever asks closes it. Here, next
  /// to the coach's client, because it lives in the same one network file -
  /// and so a test can hand in one that never leaves the machine
  /// (DECISIONS 320).
  FoodLookupFactoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'foodLookupFactoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$foodLookupFactoryHash();

  @$internal
  @override
  $ProviderElement<FoodLookup Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  FoodLookup Function() create(Ref ref) {
    return foodLookupFactory(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FoodLookup Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FoodLookup Function()>(value),
    );
  }
}

String _$foodLookupFactoryHash() => r'9f5dfd615cf5acbb4a84de87f1aa8efe0a041e04';
