import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../db/database.dart';
import '../db/database_provider.dart';

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  return AccountRepository(ref.watch(appDatabaseProvider));
});

final accountsStreamProvider = StreamProvider<List<AccountEntity>>((ref) {
  return ref.watch(accountRepositoryProvider).watchAll();
});

final defaultAccountProvider = FutureProvider<AccountEntity>((ref) {
  return ref.watch(accountRepositoryProvider).getOrCreateDefault();
});

class AccountRepository {
  final AppDatabase _db;
  AccountRepository(this._db);

  Stream<List<AccountEntity>> watchAll() {
    return (_db.select(_db.accounts)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<AccountEntity?> getDefault() {
    return (_db.select(_db.accounts)..limit(1)).getSingleOrNull();
  }

  Future<AccountEntity> getOrCreateDefault() async {
    final existing = await getDefault();
    if (existing != null) return existing;

    final id = const Uuid().v4();
    await _db.into(_db.accounts).insert(AccountsCompanion.insert(
      id: id,
      name: 'Cash',
      type: 'cash',
      currencyCode: 'USD',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ));
    return (await getDefault())!;
  }
}
