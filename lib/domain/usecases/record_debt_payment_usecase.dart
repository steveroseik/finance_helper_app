import 'package:drift/drift.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';
import '../../core/notification_service.dart';
import '../../data/db/database.dart';
import '../../data/repositories/debt_repository.dart';
import '../../data/repositories/ledger_repository.dart';
import '../validators/transaction_validator.dart';

part 'record_debt_payment_usecase.g.dart';

@riverpod
RecordDebtPaymentUseCase recordDebtPaymentUseCase(Ref ref) {
  return RecordDebtPaymentUseCase(
    ref.watch(debtRepositoryProvider),
    ref.watch(ledgerRepositoryProvider),
  );
}

class RecordDebtPaymentUseCase {
  final DebtRepository _debtRepository;
  final LedgerRepository _ledgerRepository;

  RecordDebtPaymentUseCase(this._debtRepository, this._ledgerRepository);

  Future<void> execute({
    required String debtId,
    required int amountMinor,
    required String currencyCode,
    required String personId,
    required String direction,
  }) async {
    final debt = await _debtRepository.getById(debtId);
    if (debt == null) throw Exception('Debt not found');

    final validationError = TransactionValidator.validateDebtPayment(
      paymentMinor: amountMinor,
      remainingMinor: debt.remainingAmountMinor,
    );
    if (validationError != null) throw Exception(validationError);

    final newRemaining = debt.remainingAmountMinor - amountMinor;

    await _ledgerRepository.insertLedgerTransaction(
      LedgerTransactionsCompanion.insert(
        id: const Uuid().v4(),
        type: 'debt_payment',
        amountMinor: amountMinor,
        currencyCode: currencyCode,
        accountId: '',
        counterpartyId: Value(personId),
        debtId: Value(debtId),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );

    if (newRemaining <= 0) {
      await _debtRepository.updateRemainingAmount(debtId, 0);
      await _debtRepository.updateStatus(debtId, 'settled');
      await NotificationService().cancelDebtReminders(debtId);
    } else {
      await _debtRepository.updateRemainingAmount(debtId, newRemaining);
    }
  }
}
