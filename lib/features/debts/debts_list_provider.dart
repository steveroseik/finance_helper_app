import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/db/database.dart';
import '../../data/repositories/debt_repository.dart';

final debtsProvider = StreamProvider<List<DebtEntity>>((ref) {
  final repository = ref.watch(debtRepositoryProvider);
  return repository.watchAll();
});

final activeDebtsProvider = StreamProvider<List<DebtEntity>>((ref) {
  final repository = ref.watch(debtRepositoryProvider);
  return repository.watchActive();
});
