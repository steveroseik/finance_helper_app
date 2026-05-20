import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:drift/drift.dart';
import '../../data/db/database.dart';
import '../../data/db/database_provider.dart';

part 'debt_repository.g.dart';

@riverpod
DebtRepository debtRepository(Ref ref) {
  return DebtRepository(ref.watch(appDatabaseProvider));
}

class DebtRepository {
  final AppDatabase _db;
  DebtRepository(this._db);

  Stream<List<DebtEntity>> watchAll() {
    return (_db.select(_db.debts)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Stream<List<DebtEntity>> watchActive() {
    return (_db.select(_db.debts)
          ..where((t) => t.status.equals('active'))
          ..orderBy([(t) => OrderingTerm.asc(t.dueDate)]))
        .watch();
  }

  Future<DebtEntity?> getById(String id) {
    return (_db.select(_db.debts)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Stream<DebtEntity?> watchById(String id) {
    return (_db.select(_db.debts)..where((t) => t.id.equals(id)))
        .watchSingleOrNull();
  }

  Future<void> insert(DebtsCompanion debt) async {
    await _db.into(_db.debts).insert(debt);
  }

  Future<void> updateRemainingAmount(String id, int newAmountMinor) async {
    await (_db.update(_db.debts)..where((t) => t.id.equals(id)))
        .write(DebtsCompanion(
      remainingAmountMinor: Value(newAmountMinor),
      updatedAt: Value(DateTime.now()),
    ));
  }

  Future<void> updateStatus(String id, String status) async {
    await (_db.update(_db.debts)..where((t) => t.id.equals(id)))
        .write(DebtsCompanion(
      status: Value(status),
      updatedAt: Value(DateTime.now()),
    ));
  }

  Stream<List<LedgerTransactionEntity>> watchPaymentsForDebt(String debtId) {
    return (_db.select(_db.ledgerTransactions)
          ..where((t) => t.debtId.equals(debtId))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Stream<({int owedToMeMinor, int owedByMeMinor})> watchActiveSummary() {
    return (_db.select(_db.debts)
          ..where((t) => t.status.equals('active')))
        .watch()
        .map((list) {
      final owedToMe = list
          .where((d) => d.direction == 'owed_to_me')
          .fold(0, (sum, d) => sum + d.remainingAmountMinor);
      final owedByMe = list
          .where((d) => d.direction == 'owed_by_me')
          .fold(0, (sum, d) => sum + d.remainingAmountMinor);
      return (owedToMeMinor: owedToMe, owedByMeMinor: owedByMe);
    });
  }
}
