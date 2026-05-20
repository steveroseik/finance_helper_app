// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'debt_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(debtRepository)
final debtRepositoryProvider = DebtRepositoryProvider._();

final class DebtRepositoryProvider
    extends $FunctionalProvider<DebtRepository, DebtRepository, DebtRepository>
    with $Provider<DebtRepository> {
  DebtRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'debtRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$debtRepositoryHash();

  @$internal
  @override
  $ProviderElement<DebtRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DebtRepository create(Ref ref) {
    return debtRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DebtRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DebtRepository>(value),
    );
  }
}

String _$debtRepositoryHash() => r'776c8c6e48d21c04f42558cbaa3a819244ac63a0';
