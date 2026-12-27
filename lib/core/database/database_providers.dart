import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/pending/notifications/missed_message_sample_service.dart';
import 'app_database.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final seedProvider = FutureProvider<void>((ref) async {
  final db = ref.read(appDatabaseProvider);
  await db.seedIfEmpty();
  // Remove private message text kept by older versions (see
  // MissedMessageSampleService.isLearningSample).
  await MissedMessageSampleService(db).purgeNonLearningSamples();
});

final cardsProvider = FutureProvider((ref) async {
  await ref.watch(seedProvider.future);
  return ref
      .read(appDatabaseProvider)
      .select(ref.read(appDatabaseProvider).creditCards)
      .get();
});

final transactionsProvider = FutureProvider((ref) async {
  await ref.watch(seedProvider.future);
  final db = ref.read(appDatabaseProvider);
  return (db.select(db.transactions)
        ..orderBy([(t) => OrderingTerm.desc(t.transactionDate)])
        ..limit(20))
      .get();
});
