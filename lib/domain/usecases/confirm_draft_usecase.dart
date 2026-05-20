import 'package:drift/drift.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';
import '../../data/db/database.dart';
import '../../data/repositories/draft_repository.dart';
import '../../data/repositories/ledger_repository.dart';

part 'confirm_draft_usecase.g.dart';

@riverpod
ConfirmDraftUseCase confirmDraftUseCase(Ref ref) {
  return ConfirmDraftUseCase(
    ref.watch(draftRepositoryProvider),
    ref.watch(ledgerRepositoryProvider),
  );
}

class ConfirmDraftUseCase {
  final DraftRepository _draftRepository;
  final LedgerRepository _ledgerRepository;

  ConfirmDraftUseCase(this._draftRepository, this._ledgerRepository);

  /// Returns the ID of the newly created ledger transaction.
  Future<String> execute({
    required String draftId,
    required int amountMinor,
    required String currencyCode,
    required String type,
    required String accountId,
    String? categoryId,
    String? merchantOrPerson,
    String? notes,
    DateTime? transactionDate,
  }) async {
    final txId = const Uuid().v4();

    await _ledgerRepository.insertLedgerTransaction(LedgerTransactionsCompanion.insert(
      id: txId,
      type: type,
      amountMinor: amountMinor,
      currencyCode: currencyCode,
      accountId: accountId,
      categoryId: Value(categoryId),
      counterpartyId: Value(merchantOrPerson),
      notes: Value(notes),
      sourceDraftId: Value(draftId),
      createdAt: transactionDate ?? DateTime.now(),
      updatedAt: DateTime.now(),
    ));

    await _draftRepository.updateDraftStatus(draftId, 'confirmed');

    return txId;
  }
}
