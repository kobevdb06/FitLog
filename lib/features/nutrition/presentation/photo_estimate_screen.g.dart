// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'photo_estimate_screen.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(photoEstimator)
final photoEstimatorProvider = PhotoEstimatorProvider._();

final class PhotoEstimatorProvider
    extends $FunctionalProvider<PhotoEstimator, PhotoEstimator, PhotoEstimator>
    with $Provider<PhotoEstimator> {
  PhotoEstimatorProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'photoEstimatorProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$photoEstimatorHash();

  @$internal
  @override
  $ProviderElement<PhotoEstimator> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PhotoEstimator create(Ref ref) {
    return photoEstimator(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PhotoEstimator value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PhotoEstimator>(value),
    );
  }
}

String _$photoEstimatorHash() => r'688e781daac5588fa806b4e03051a15f2c8ac540';

/// Whether the photo button is there: nutrition on and a key for the coach.

@ProviderFor(photoEstimateAvailable)
final photoEstimateAvailableProvider = PhotoEstimateAvailableProvider._();

/// Whether the photo button is there: nutrition on and a key for the coach.

final class PhotoEstimateAvailableProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether the photo button is there: nutrition on and a key for the coach.
  PhotoEstimateAvailableProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'photoEstimateAvailableProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$photoEstimateAvailableHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return photoEstimateAvailable(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$photoEstimateAvailableHash() =>
    r'6ba65e680bd91554a61998167c4df96c73f23b84';
