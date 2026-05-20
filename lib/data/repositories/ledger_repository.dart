import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:drift/drift.dart';
import '../../data/db/database.dart';
import '../../data/db/database_provider.dart';

part 'ledger_repository.g.dart';

@riverpod
LedgerRepository ledgerRepository(Ref ref) {
  return LedgerRepository(ref.watch(appDatabaseProvider));
}

class LedgerRepository {
  final AppDatabase _db;
  LedgerRepository(this._db);

  Future<void> insertLedgerTransaction(LedgerTransactionsCompanion transaction) async {
    await _db.into(_db.ledgerTransactions).insert(transaction);
  }

  Stream<List<LedgerTransactionEntity>> watchAll() {
    return (_db.select(_db.ledgerTransactions)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Stream<List<LedgerTransactionEntity>> watchRecent(int limit) {
    return (_db.select(_db.ledgerTransactions)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
          ..limit(limit))
        .watch();
  }

  Stream<List<LedgerTransactionEntity>> watchMonth(int year, int month) {
    final start = DateTime(year, month, 1);
    final end = month < 12 ? DateTime(year, month + 1, 1) : DateTime(year + 1, 1, 1);
    return (_db.select(_db.ledgerTransactions)
          ..where((t) =>
              t.createdAt.isBiggerOrEqualValue(start) &
              t.createdAt.isSmallerThanValue(end))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Future<void> deleteTransaction(String id) {
    return (_db.delete(_db.ledgerTransactions)..where((t) => t.id.equals(id))).go();
  }
}
