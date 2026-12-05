// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'nutrition_lookup.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(nutritionLookup)
final nutritionLookupProvider = NutritionLookupProvider._();

final class NutritionLookupProvider
    extends
        $FunctionalProvider<NutritionLookup, NutritionLookup, NutritionLookup>
    with $Provider<NutritionLookup> {
  NutritionLookupProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'nutritionLookupProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$nutritionLookupHash();

  @$internal
  @override
  $ProviderElement<NutritionLookup> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  NutritionLookup create(Ref ref) {
    return nutritionLookup(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NutritionLookup value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NutritionLookup>(value),
    );
  }
}

String _$nutritionLookupHash() => r'd5ef71732109ff2e8dd4137a6c9fd215655b3916';
