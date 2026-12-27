import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_providers.dart';
import 'transaction_engine.dart';

final transactionEngineProvider = Provider<TransactionEngine>((ref) {
  return TransactionEngine(ref.read(appDatabaseProvider));
});

class PaymentSourcesData {
  const PaymentSourcesData({
    required this.banks,
    required this.cards,
    required this.cashWallets,
  });

  final List<BankAccount> banks;
  final List<CreditCard> cards;
  final List<CashWallet> cashWallets;
}

final expenseListProvider = FutureProvider((ref) async {
  await ref.watch(seedProvider.future);
  final db = ref.read(appDatabaseProvider);
  return (db.select(
    db.transactions,
  )..orderBy([(t) => OrderingTerm.desc(t.transactionDate)])).get();
});

final paymentSourcesProvider = FutureProvider((ref) async {
  await ref.watch(seedProvider.future);
  final db = ref.read(appDatabaseProvider);
  final banks = await db.select(db.bankAccounts).get();
  final cards = await db.select(db.creditCards).get();
  final cashWallets = await db.select(db.cashWallets).get();
  return PaymentSourcesData(
    banks: banks,
    cards: cards,
    cashWallets: cashWallets,
  );
});

// Auto-disposed so each visit to a form offers what was saved since the last.
final recoverablePartySuggestionsProvider =
    FutureProvider.autoDispose<List<String>>((ref) async {
      await ref.watch(seedProvider.future);
      final db = ref.read(appDatabaseProvider);
      // Most recent first, so the first chips shown are the people the user
      // paid for lately.
      final entries = <(DateTime, String?)>[
        ...(await db.select(db.transactions).get()).map(
          (t) => (t.transactionDate, t.recoverablePartyName),
        ),
        ...(await db.select(db.pendingTransactions).get()).map(
          (t) => (t.transactionDate, t.recoverablePartyName),
        ),
      ]..sort((a, b) => b.$1.compareTo(a.$1));
      // De-duplicate case/whitespace variants so the same person is suggested once.
      final byKey = <String, String>{};
      for (final (_, raw) in entries) {
        final name = raw?.trim().replaceAll(RegExp(r'\s+'), ' ');
        if (name == null || name.isEmpty) continue;
        byKey.putIfAbsent(name.toLowerCase(), () => name);
      }
      return byKey.values.toList(growable: false);
    });

/// Transaction types a user enters by hand as everyday spending. System
/// rows (transfers, card payments, EMIs, refunds, income) are not offered as
/// quick-fill templates.
const _quickFillTypes = {'cash', 'upi', 'bank', 'creditCard'};

/// The latest few distinct expenses (by title), used as one-tap templates on
/// the Add Expense screen.
final recentExpenseTemplatesProvider =
    FutureProvider.autoDispose<List<Transaction>>((ref) async {
      await ref.watch(seedProvider.future);
      final db = ref.read(appDatabaseProvider);
      final rows =
          await (db.select(db.transactions)
                ..where((t) => t.type.isIn(_quickFillTypes))
                ..orderBy([(t) => OrderingTerm.desc(t.transactionDate)])
                ..limit(40))
              .get();
      final seen = <String>{};
      final templates = <Transaction>[];
      for (final row in rows) {
        final key = row.title.trim().toLowerCase();
        if (key.isEmpty || key.endsWith(' expense') || !seen.add(key)) continue;
        templates.add(row);
        if (templates.length == 2) break;
      }
      return templates;
    });
