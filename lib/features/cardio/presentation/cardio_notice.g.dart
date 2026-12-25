// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cardio_notice.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Keeps the notification of a running session in step with it. Android
/// counts the time in it by itself, so it is only posted again when you pause,
/// go on or stop.

@ProviderFor(cardioNotice)
final cardioNoticeProvider = CardioNoticeProvider._();

/// Keeps the notification of a running session in step with it. Android
/// counts the time in it by itself, so it is only posted again when you pause,
/// go on or stop.

final class CardioNoticeProvider extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Keeps the notification of a running session in step with it. Android
  /// counts the time in it by itself, so it is only posted again when you pause,
  /// go on or stop.
  CardioNoticeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'cardioNoticeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$cardioNoticeHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return cardioNotice(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$cardioNoticeHash() => r'5f4e84aa5140e558d16e54d8d332dfd14570f391';
