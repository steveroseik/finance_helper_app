// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'confirm_draft_usecase.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(confirmDraftUseCase)
final confirmDraftUseCaseProvider = ConfirmDraftUseCaseProvider._();

final class ConfirmDraftUseCaseProvider
    extends
        $FunctionalProvider<
          ConfirmDraftUseCase,
          ConfirmDraftUseCase,
          ConfirmDraftUseCase
        >
    with $Provider<ConfirmDraftUseCase> {
  ConfirmDraftUseCaseProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'confirmDraftUseCaseProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$confirmDraftUseCaseHash();

  @$internal
  @override
  $ProviderElement<ConfirmDraftUseCase> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ConfirmDraftUseCase create(Ref ref) {
    return confirmDraftUseCase(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ConfirmDraftUseCase value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ConfirmDraftUseCase>(value),
    );
  }
}

String _$confirmDraftUseCaseHash() =>
    r'9b9a3cdd2c275ed0b65fb28a610f549583f074a0';
