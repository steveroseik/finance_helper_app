import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import '../../core/encryption_service.dart';
import 'tables.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    Accounts,
    Categories,
    Merchants,
    MerchantAliases,
    Tags,
    DraftActions,
    Attachments,
    LedgerTransactions,
    TransactionTags,
    Debts,
    Reminders,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(ledgerTransactions, ledgerTransactions.debtId);
      }
    },
  );
}

LazyDatabase _openConnection() {
  final encryptionService = EncryptionService();

  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'finance_helper.sqlite'));

    final key = await encryptionService.getOrCreateKey();

    return NativeDatabase.createInBackground(
      file,
      setup: (db) {
        db.execute("PRAGMA key = '$key'");
      },
    );
  });
}
