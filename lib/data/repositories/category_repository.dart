import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../db/database.dart';
import '../db/database_provider.dart';

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  final repo = CategoryRepository(ref.watch(appDatabaseProvider));
  repo.seedIfEmpty();
  return repo;
});

final categoriesMapProvider = StreamProvider<Map<String, CategoryEntity>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchAll().map((list) {
    return {for (final c in list) c.id: c};
  });
});

class CategoryRepository {
  final AppDatabase _db;
  CategoryRepository(this._db);

  static const _seeds = [
    // (id, name, icon, color, isExpense)
    ('cat_food',    'Food & Dining',    '🍔', '#EF5350', true),
    ('cat_trans',   'Transport',        '🚗', '#26A69A', true),
    ('cat_bills',   'Bills & Utils',    '💡', '#42A5F5', true),
    ('cat_shop',    'Shopping',         '🛍️', '#66BB6A', true),
    ('cat_health',  'Health',           '💊', '#FFA726', true),
    ('cat_ent',     'Entertainment',    '🎬', '#AB47BC', true),
    ('cat_edu',     'Education',        '📚', '#5C6BC0', true),
    ('cat_other_e', 'Other',            '💸', '#9E9E9E', true),
    ('cat_salary',  'Salary',           '💼', '#2E7D32', false),
    ('cat_free',    'Freelance',        '💻', '#558B2F', false),
    ('cat_invest',  'Investment',       '📈', '#00695C', false),
    ('cat_other_i', 'Other Income',     '💰', '#0277BD', false),
  ];

  Stream<List<CategoryEntity>> watchAll() {
    return (_db.select(_db.categories)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Stream<List<CategoryEntity>> watchByType({required bool isExpense}) {
    return (_db.select(_db.categories)
          ..where((t) => t.isExpense.equals(isExpense))
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<CategoryEntity?> getById(String id) {
    return (_db.select(_db.categories)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> seedIfEmpty() async {
    final existing = await _db.select(_db.categories).get();
    if (existing.isNotEmpty) return;

    await _db.batch((batch) {
      for (final s in _seeds) {
        batch.insert(
          _db.categories,
          CategoriesCompanion.insert(
            id: s.$1,
            name: s.$2,
            icon: Value(s.$3),
            color: Value(s.$4),
            isExpense: Value(s.$5),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      }
    });
  }
}
