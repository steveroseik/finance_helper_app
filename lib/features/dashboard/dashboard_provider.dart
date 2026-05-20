import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/db/database.dart';
import '../../data/repositories/debt_repository.dart';
import '../../data/repositories/ledger_repository.dart';

final recentTransactionsProvider = StreamProvider<List<LedgerTransactionEntity>>((ref) {
  return ref.watch(ledgerRepositoryProvider).watchRecent(5);
});

final currentMonthTransactionsProvider = StreamProvider<List<LedgerTransactionEntity>>((ref) {
  final now = DateTime.now();
  return ref.watch(ledgerRepositoryProvider).watchMonth(now.year, now.month);
});

final debtSummaryProvider =
    StreamProvider<({int owedToMeMinor, int owedByMeMinor})>((ref) {
  return ref.watch(debtRepositoryProvider).watchActiveSummary();
});
