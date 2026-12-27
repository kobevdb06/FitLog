// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cardio_notice.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(cardioNoticePoster)
final cardioNoticePosterProvider = CardioNoticePosterProvider._();

final class CardioNoticePosterProvider
    extends
        $FunctionalProvider<
          CardioNoticePoster,
          CardioNoticePoster,
          CardioNoticePoster
        >
    with $Provider<CardioNoticePoster> {
  CardioNoticePosterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'cardioNoticePosterProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$cardioNoticePosterHash();

  @$internal
  @override
  $ProviderElement<CardioNoticePoster> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  CardioNoticePoster create(Ref ref) {
    return cardioNoticePoster(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CardioNoticePoster value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CardioNoticePoster>(value),
    );
  }
}

String _$cardioNoticePosterHash() =>
    r'48e600dccccf381e5a8b57c7626be5d373103905';

/// Where Pauze and Verder come in: the phone's channel, or none.

@ProviderFor(cardioNoticeChannel)
final cardioNoticeChannelProvider = CardioNoticeChannelProvider._();

/// Where Pauze and Verder come in: the phone's channel, or none.

final class CardioNoticeChannelProvider
    extends
        $FunctionalProvider<
          CardioNoticeChannel?,
          CardioNoticeChannel?,
          CardioNoticeChannel?
        >
    with $Provider<CardioNoticeChannel?> {
  /// Where Pauze and Verder come in: the phone's channel, or none.
  CardioNoticeChannelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'cardioNoticeChannelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$cardioNoticeChannelHash();

  @$internal
  @override
  $ProviderElement<CardioNoticeChannel?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  CardioNoticeChannel? create(Ref ref) {
    return cardioNoticeChannel(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CardioNoticeChannel? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CardioNoticeChannel?>(value),
    );
  }
}

String _$cardioNoticeChannelHash() =>
    r'4271bc028a2ee7b26ec9bbbc7afed218a9fd1356';

/// Keeps the notification of a running session in step with it. Android moves
/// the time and the bar in it by itself, so it is only posted again when that
/// went another way: a pause, another speed, another goal (DECISIONS 388).

@ProviderFor(CardioNotice)
final cardioNoticeProvider = CardioNoticeProvider._();

/// Keeps the notification of a running session in step with it. Android moves
/// the time and the bar in it by itself, so it is only posted again when that
/// went another way: a pause, another speed, another goal (DECISIONS 388).
final class CardioNoticeProvider extends $NotifierProvider<CardioNotice, void> {
  /// Keeps the notification of a running session in step with it. Android moves
  /// the time and the bar in it by itself, so it is only posted again when that
  /// went another way: a pause, another speed, another goal (DECISIONS 388).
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
  CardioNotice create() => CardioNotice();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$cardioNoticeHash() => r'60bfe17bd305e0c801f321f4b9cbaec56df9d554';

/// Keeps the notification of a running session in step with it. Android moves
/// the time and the bar in it by itself, so it is only posted again when that
/// went another way: a pause, another speed, another goal (DECISIONS 388).

abstract class _$CardioNotice extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<void, void>,
              void,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
