import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:drift/drift.dart';
import '../../data/db/database.dart';
import '../../data/db/database_provider.dart';

part 'draft_repository.g.dart';

@riverpod
DraftRepository draftRepository(Ref ref) {
  return DraftRepository(ref.watch(appDatabaseProvider));
}

class DraftRepository {
  final AppDatabase _db;
  DraftRepository(this._db);

  Stream<List<DraftActionEntity>> watchPendingDrafts() {
    return (_db.select(_db.draftActions)
          ..where((t) => t.status.equals('pending'))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Future<void> updateDraftStatus(String id, String status) async {
    await (_db.update(_db.draftActions)..where((t) => t.id.equals(id)))
        .write(DraftActionsCompanion(
            status: Value(status), updatedAt: Value(DateTime.now())));
  }

  Future<DraftActionEntity?> getById(String id) {
    return (_db.select(_db.draftActions)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> addDummyDraft(DraftActionEntity draft) async {
    await _db.into(_db.draftActions).insert(draft);
  }
}
