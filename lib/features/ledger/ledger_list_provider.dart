import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/db/database.dart';
import '../../data/repositories/ledger_repository.dart';

final ledgerTransactionsProvider = StreamProvider<List<LedgerTransactionEntity>>((ref) {
  final repository = ref.watch(ledgerRepositoryProvider);
  return repository.watchAll();
});
