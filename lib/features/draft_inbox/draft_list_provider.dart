import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/db/database.dart';
import '../../data/repositories/draft_repository.dart';

final pendingDraftsProvider = StreamProvider<List<DraftActionEntity>>((ref) {
  final repository = ref.watch(draftRepositoryProvider);
  return repository.watchPendingDrafts();
});
