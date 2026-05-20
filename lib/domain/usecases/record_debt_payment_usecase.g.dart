// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'record_debt_payment_usecase.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(recordDebtPaymentUseCase)
final recordDebtPaymentUseCaseProvider = RecordDebtPaymentUseCaseProvider._();

final class RecordDebtPaymentUseCaseProvider
    extends
        $FunctionalProvider<
          RecordDebtPaymentUseCase,
          RecordDebtPaymentUseCase,
          RecordDebtPaymentUseCase
        >
    with $Provider<RecordDebtPaymentUseCase> {
  RecordDebtPaymentUseCaseProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recordDebtPaymentUseCaseProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recordDebtPaymentUseCaseHash();

  @$internal
  @override
  $ProviderElement<RecordDebtPaymentUseCase> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  RecordDebtPaymentUseCase create(Ref ref) {
    return recordDebtPaymentUseCase(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RecordDebtPaymentUseCase value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RecordDebtPaymentUseCase>(value),
    );
  }
}

String _$recordDebtPaymentUseCaseHash() =>
    r'3b0ab36c6e84b5ce49cae22f30619b605f0db215';
