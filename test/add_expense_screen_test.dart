import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:finarc/core/database/app_database.dart';
import 'package:finarc/core/database/database_providers.dart';
import 'package:finarc/features/expenses/presentation/add_expense_screen.dart';
import 'package:finarc/features/expenses/presentation/add_income_screen.dart';
import 'package:finarc/features/expenses/presentation/entry_date_time_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AppDatabase> createDb({
    int cashWallets = 1,
    int banks = 1,
    int cards = 1,
  }) async {
    final db = AppDatabase(NativeDatabase.memory());
    for (var i = 0; i < cashWallets; i++) {
      await db
          .into(db.cashWallets)
          .insert(
            CashWalletsCompanion.insert(
              walletName: 'Cash Wallet ${i + 1}',
              currentBalance: const drift.Value(5000),
            ),
          );
    }
    for (var i = 0; i < banks; i++) {
      await db
          .into(db.bankAccounts)
          .insert(
            BankAccountsCompanion.insert(
              bankName: 'Kotak',
              accountName: 'Kotak Salary ${i + 1}',
              accountType: 'Savings',
              currentBalance: const drift.Value(25000),
            ),
          );
    }
    for (var i = 0; i < cards; i++) {
      await db
          .into(db.creditCards)
          .insert(
            CreditCardsCompanion.insert(
              bankName: 'HDFC',
              nickname: 'HDFC Millennia ${i + 1}',
              last4: '${1234 + i}',
              maskedNumber: '**** **** **** ${1234 + i}',
              creditLimit: 100000,
              billingDay: 20,
              dueDay: 5,
            ),
          );
    }
    return db;
  }

  Widget wrap(AppDatabase db, Widget child) {
    return ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: MaterialApp(home: child),
    );
  }

  Future<Transaction?> latestTransaction(AppDatabase db) {
    return (db.select(db.transactions)
          ..orderBy([(t) => drift.OrderingTerm.desc(t.id)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> enterAmount(WidgetTester tester, String value) async {
    await tester.enterText(find.byType(TextFormField).first, value);
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.dragUntilVisible(
      finder,
      find.byType(ListView).first,
      const Offset(0, -220),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openForOthers(WidgetTester tester) async {
    final toggle = find.byKey(const Key('expense-for-others-toggle'));
    await scrollTo(tester, toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
  }

  Future<void> insertExpense(
    AppDatabase db, {
    required String title,
    required double amount,
    required DateTime date,
    String type = 'upi',
    String category = 'Food',
    String? party,
  }) {
    return db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            type: type,
            amount: amount,
            title: title,
            category: category,
            transactionDate: date,
            paymentSourceType: type,
            paymentSourceId: 1,
            isForOthers: drift.Value(party != null),
            recoverablePartyName: drift.Value(party),
          ),
        );
  }

  testWidgets('For others is collapsed until switched on', (tester) async {
    final db = await createDb(cashWallets: 1);
    addTearDown(() async => db.close());

    await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('expense-for-others-person')), findsNothing);
    await openForOthers(tester);
    expect(find.byKey(const Key('expense-for-others-person')), findsOneWidget);
  });

  testWidgets('Recent chips show the 2 latest distinct expenses and fill '
      'the form', (tester) async {
    final db = await createDb(cashWallets: 1, banks: 1, cards: 1);
    addTearDown(() async => db.close());
    final now = DateTime.now();
    await insertExpense(
      db,
      title: 'Old Cafe',
      amount: 90,
      date: now.subtract(const Duration(days: 3)),
    );
    await insertExpense(
      db,
      title: 'Swiggy',
      amount: 450,
      date: now.subtract(const Duration(days: 2)),
    );
    await insertExpense(
      db,
      title: 'Chai Point',
      amount: 120,
      date: now.subtract(const Duration(days: 1)),
    );
    await insertExpense(
      db,
      title: 'Chai Point',
      amount: 80,
      date: now.subtract(const Duration(hours: 2)),
      category: 'Snacks',
    );

    await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
    await tester.pumpAndSettle();

    expect(find.textContaining('Chai Point ·'), findsOneWidget);
    expect(find.textContaining('Swiggy ·'), findsOneWidget);
    expect(find.textContaining('Old Cafe'), findsNothing);

    await tester.tap(find.textContaining('Chai Point ·'));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('Save Expense'));
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();

    final saved = await latestTransaction(db);
    expect(saved!.title, 'Chai Point');
    expect(saved.amount, 80);
    expect(saved.category, 'Snacks');
    expect(saved.paymentSourceType, 'upi');
  });

  testWidgets('Opening for someone shows the 2 most recent people', (
    tester,
  ) async {
    final db = await createDb(cashWallets: 1);
    addTearDown(() async => db.close());
    final now = DateTime.now();
    await insertExpense(
      db,
      title: 'Lunch',
      amount: 300,
      date: now.subtract(const Duration(days: 5)),
      party: 'Aman',
    );
    await insertExpense(
      db,
      title: 'Movie',
      amount: 500,
      date: now.subtract(const Duration(days: 2)),
      party: 'Zoya',
    );
    await insertExpense(
      db,
      title: 'Cab',
      amount: 200,
      date: now.subtract(const Duration(days: 1)),
      party: 'Riya',
    );

    await tester.pumpWidget(
      wrap(db, const AddExpenseScreen(startForOthers: true)),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('expense-recent-person-Riya')), findsOneWidget);
    expect(find.byKey(const Key('expense-recent-person-Zoya')), findsOneWidget);
    expect(find.byKey(const Key('expense-recent-person-Aman')), findsNothing);

    await enterAmount(tester, '600');
    await tester.tap(find.byKey(const Key('expense-recent-person-Riya')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('Save Expense'));
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();

    final saved = await latestTransaction(db);
    expect(saved!.isForOthers, true);
    expect(saved.recoverablePartyName, 'Riya');
    expect(saved.recoverableAmount, 600);
  });

  testWidgets('Switching for others off drops the person', (tester) async {
    final db = await createDb(cashWallets: 1);
    addTearDown(() async => db.close());

    await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
    await tester.pumpAndSettle();

    await enterAmount(tester, '700');
    await openForOthers(tester);
    await tester.enterText(
      find.byKey(const Key('expense-for-others-person')),
      'Aman',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expense-for-others-toggle')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('Save Expense'));
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();

    final saved = await latestTransaction(db);
    expect(saved!.isForOthers, false);
    expect(saved.recoverablePartyName, isNull);
  });

  testWidgets(
    'Add Expense renders square payment mode options without wallet',
    (tester) async {
      final db = await createDb();
      addTearDown(() async => db.close());

      await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('expense-mode-cash')), findsOneWidget);
      expect(find.byKey(const Key('expense-mode-upi')), findsOneWidget);
      expect(find.byKey(const Key('expense-mode-creditCard')), findsOneWidget);
      expect(find.byKey(const Key('expense-mode-bank')), findsOneWidget);
      expect(find.byKey(const Key('expense-mode-wallet')), findsNothing);
    },
  );

  testWidgets('Cash mode still maps to cash wallet source', (tester) async {
    final db = await createDb(cashWallets: 1, banks: 1, cards: 1);
    addTearDown(() async => db.close());

    await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
    await tester.pumpAndSettle();

    await enterAmount(tester, '300');
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();

    final saved = await latestTransaction(db);
    expect(saved, isNotNull);
    expect(saved!.paymentSourceType, 'cash');
    expect(saved.paymentSourceId, isNotNull);
  });

  testWidgets('Amazon Pay wallet can be used as cash source', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    await db
        .into(db.cashWallets)
        .insert(
          CashWalletsCompanion.insert(
            walletName: 'Amazon Pay',
            walletType: const drift.Value('amazonPay'),
            currentBalance: const drift.Value(5000),
          ),
        );
    addTearDown(() async => db.close());

    await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
    await tester.pumpAndSettle();

    expect(find.textContaining('Amazon Pay'), findsOneWidget);
    await enterAmount(tester, '300');
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();

    final saved = await latestTransaction(db);
    expect(saved, isNotNull);
    expect(saved!.paymentSourceType, 'cash');
  });

  testWidgets('Add Expense default category remains General when untouched', (
    tester,
  ) async {
    final db = await createDb();
    addTearDown(() async => db.close());

    await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
    await tester.pumpAndSettle();

    await enterAmount(tester, '110');
    await scrollTo(tester, find.text('Save Expense'));
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();

    final saved = await latestTransaction(db);
    expect(saved, isNotNull);
    expect(saved!.category, 'General');
  });

  testWidgets(
    'Add Expense allows empty merchant/title and saves fallback title',
    (tester) async {
      final db = await createDb(cashWallets: 1);
      addTearDown(() async => db.close());

      await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
      await tester.pumpAndSettle();

      await enterAmount(tester, '250');
      await scrollTo(tester, find.text('Save Expense'));
      await tester.tap(find.text('Save Expense'));
      await tester.pumpAndSettle();

      final saved = await latestTransaction(db);
      expect(saved, isNotNull);
      expect(saved!.title, 'General Expense');
      expect(saved.category, 'General');
    },
  );

  testWidgets('For Others field empty means not for others', (tester) async {
    final db = await createDb(cashWallets: 1);
    addTearDown(() async => db.close());

    await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
    await tester.pumpAndSettle();

    await enterAmount(tester, '250');
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();

    final saved = await latestTransaction(db);
    expect(saved, isNotNull);
    expect(saved!.isForOthers, false);
    expect(saved.recoverablePartyName, isNull);
    expect(saved.recoverableAmount, isNull);
  });

  testWidgets('For Others name creates recoverable', (tester) async {
    final db = await createDb(cashWallets: 1);
    addTearDown(() async => db.close());

    await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
    await tester.pumpAndSettle();

    await enterAmount(tester, '1000');
    await openForOthers(tester);
    final personInput = find.byKey(const Key('expense-for-others-person'));
    await tester.enterText(personInput, 'Riya');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();

    final saved = await latestTransaction(db);
    expect(saved, isNotNull);
    expect(saved!.isForOthers, true);
    expect(saved.recoverablePartyName, 'Riya');
    expect(saved.recoverableAmount, 1000);
  });

  testWidgets('Their share saves a partial recoverable', (tester) async {
    final db = await createDb(cashWallets: 1);
    addTearDown(() async => db.close());

    await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
    await tester.pumpAndSettle();

    await enterAmount(tester, '1000');
    await openForOthers(tester);
    await tester.enterText(
      find.byKey(const Key('expense-for-others-person')),
      'Riya',
    );
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('expense-their-share')));
    await tester.enterText(find.byKey(const Key('expense-their-share')), '400');
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('Riya owes you'));
    expect(find.text('Riya owes you'), findsOneWidget);
    await scrollTo(tester, find.text('Save Expense'));
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();

    final saved = await latestTransaction(db);
    expect(saved, isNotNull);
    expect(saved!.amount, 1000);
    expect(saved.isForOthers, true);
    expect(saved.recoverableBaseAmount, 400);
    expect(saved.recoverableAmount, 400);
  });

  testWidgets('Their share above the amount is rejected', (tester) async {
    final db = await createDb(cashWallets: 1);
    addTearDown(() async => db.close());

    await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
    await tester.pumpAndSettle();

    await enterAmount(tester, '1000');
    await openForOthers(tester);
    await tester.enterText(
      find.byKey(const Key('expense-for-others-person')),
      'Riya',
    );
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('expense-their-share')));
    await tester.enterText(
      find.byKey(const Key('expense-their-share')),
      '1500',
    );
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('Save Expense'));
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();

    expect(await latestTransaction(db), isNull);
  });

  testWidgets('Clearing For Others removes recoverable metadata', (
    tester,
  ) async {
    final db = await createDb(cashWallets: 1);
    addTearDown(() async => db.close());

    await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
    await tester.pumpAndSettle();

    await enterAmount(tester, '900');
    await openForOthers(tester);
    final personField = find.byKey(const Key('expense-for-others-person'));
    await tester.enterText(personField, 'Aman');
    await tester.pumpAndSettle();
    await tester.enterText(personField, '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();

    final saved = await latestTransaction(db);
    expect(saved, isNotNull);
    expect(saved!.isForOthers, false);
    expect(saved.recoverablePartyName, isNull);
    expect(saved.recoverableAmount, isNull);
  });

  testWidgets('Save & Add Another keeps date and source for the next one', (
    tester,
  ) async {
    final db = await createDb(banks: 2);
    addTearDown(() async => db.close());
    final past = DateTime.now().subtract(const Duration(days: 40));

    await tester.pumpWidget(wrap(db, AddExpenseScreen(initialDateTime: past)));
    await tester.pumpAndSettle();

    await scrollTo(tester, find.byKey(const Key('expense-mode-bank')));
    await tester.tap(find.byKey(const Key('expense-mode-bank')));
    await tester.pumpAndSettle();
    final picker = find.byKey(const ValueKey('source-picker-bank')).first;
    await tester.ensureVisible(picker);
    await tester.pumpAndSettle();
    await tester.tap(picker);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Kotak Salary 2').last);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, 3000));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), '450');
    await tester.enterText(find.byType(TextFormField).at(1), 'Old dinner');
    await tester.pumpAndSettle();
    // A double tap must still save only once.
    await tester.tap(find.text('Save & Add Another'));
    await tester.tap(find.text('Save & Add Another'));
    await tester.pumpAndSettle();

    expect(find.text('Add Expense'), findsOneWidget);
    expect(find.textContaining('Saved Old dinner'), findsOneWidget);
    expect(await db.select(db.transactions).get(), hasLength(1));
    // The one just saved is offered as a recent expense straight away.
    expect(find.textContaining('Old dinner ·'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), '90');
    await tester.enterText(find.byType(TextFormField).at(1), 'Old tea');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Expense'));
    await tester.pumpAndSettle();

    final saved = await db.select(db.transactions).get();
    expect(saved.map((t) => t.title), ['Old dinner', 'Old tea']);
    expect(saved.map((t) => t.amount), [450, 90]);
    expect(saved.map((t) => t.paymentSourceType).toSet(), {'bank'});
    expect(saved.map((t) => t.paymentSourceId).toSet(), {2});
    for (final t in saved) {
      expect(
        (
          t.transactionDate.year,
          t.transactionDate.month,
          t.transactionDate.day,
        ),
        (past.year, past.month, past.day),
      );
    }
    final banks = await db.select(db.bankAccounts).get();
    expect(banks.map((b) => b.currentBalance), [25000, 25000]);
  });

  testWidgets('Save & Add Another shows the new balance', (tester) async {
    final db = await createDb();
    addTearDown(() async => db.close());

    await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
    await tester.pumpAndSettle();
    await enterAmount(tester, '100');
    await scrollTo(tester, find.byKey(const Key('expense-mode-bank')));
    await tester.tap(find.byKey(const Key('expense-mode-bank')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.textContaining('Using account'));
    expect(find.textContaining('25,000'), findsOneWidget);

    await tester.tap(find.text('Save & Add Another'));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.textContaining('Using account'));
    expect(find.textContaining('24,900'), findsOneWidget);
  });

  testWidgets('Past dates say the balance will not change', (tester) async {
    final db = await createDb();
    addTearDown(() async => db.close());

    await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('Yesterday'));
    expect(find.textContaining('Past date:'), findsNothing);

    await tester.tap(find.text('Yesterday'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Past date:'), findsOneWidget);
  });

  testWidgets('Add Expense bottom button is visible and bottom-aligned', (
    tester,
  ) async {
    final db = await createDb();
    addTearDown(() async => db.close());
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(390, 844));

    await tester.pumpWidget(wrap(db, const AddExpenseScreen()));
    await tester.pumpAndSettle();

    final buttonFinder = find.text('Save Expense');
    expect(buttonFinder, findsOneWidget);
    final buttonRect = tester.getRect(buttonFinder);
    expect(buttonRect.bottom, greaterThan(760));
  });

  testWidgets(
    'Add Expense transaction time uses current timestamp, not midnight',
    (tester) async {
      final db = await createDb();
      addTearDown(() async => db.close());

      final seededNow = DateTime(2026, 5, 31, 14, 37, 10);
      await tester.pumpWidget(
        wrap(db, AddExpenseScreen(initialDateTime: seededNow)),
      );
      await tester.pumpAndSettle();

      await enterAmount(tester, '100');
      await scrollTo(tester, find.text('Save Expense'));
      await tester.tap(find.text('Save Expense'));
      await tester.pumpAndSettle();

      final saved = await latestTransaction(db);
      expect(saved, isNotNull);
      expect(saved!.transactionDate.hour, 14);
      expect(saved.transactionDate.minute, 37);
    },
  );

  test('changing date preserves existing time components', () {
    final existing = DateTime(2026, 5, 10, 14, 35, 21, 120, 450);
    final pickedDate = DateTime(2026, 6, 12);
    final merged = mergeDateWithExistingTime(
      pickedDate: pickedDate,
      existing: existing,
    );

    expect(merged.year, 2026);
    expect(merged.month, 6);
    expect(merged.day, 12);
    expect(merged.hour, 14);
    expect(merged.minute, 35);
    expect(merged.second, 21);
    expect(merged.millisecond, 120);
    expect(merged.microsecond, 450);
  });

  testWidgets('Add Income empty title can save and uses fallback title', (
    tester,
  ) async {
    final db = await createDb();
    addTearDown(() async => db.close());

    await tester.pumpWidget(
      wrap(
        db,
        AddIncomeScreen(
          initialDateTime: DateTime.now().add(const Duration(minutes: 5)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await enterAmount(tester, '500');
    await scrollTo(tester, find.text('Save Income'));
    await tester.tap(find.text('Save Income'));
    await tester.pumpAndSettle();

    final saved = await latestTransaction(db);
    expect(saved, isNotNull);
    expect(saved!.title, 'Income');
    expect(saved.type, 'income');
  });

  testWidgets('Add Income uses destination selector with card refund mode', (
    tester,
  ) async {
    final db = await createDb();
    addTearDown(() async => db.close());

    await tester.pumpWidget(wrap(db, const AddIncomeScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Receive into'), findsOneWidget);
    expect(find.byKey(const Key('income-mode-cash')), findsOneWidget);
    expect(find.byKey(const Key('income-mode-upi')), findsOneWidget);
    expect(find.byKey(const Key('income-mode-bank')), findsOneWidget);
    expect(find.byKey(const Key('income-mode-creditCard')), findsOneWidget);
    expect(find.byKey(const Key('income-mode-wallet')), findsNothing);
    expect(find.text('Category'), findsNothing);
  });

  testWidgets(
    'Add Income card destination saves refund and reduces outstanding',
    (tester) async {
      final db = await createDb();
      addTearDown(() async => db.close());
      final card = await db.select(db.creditCards).getSingle();
      await (db.update(
        db.creditCards,
      )..where((c) => c.id.equals(card.id))).write(
        const CreditCardsCompanion(currentOutstanding: drift.Value(1000)),
      );

      await tester.pumpWidget(wrap(db, const AddIncomeScreen()));
      await tester.pumpAndSettle();

      await enterAmount(tester, '250');
      await tester.tap(find.byKey(const Key('income-mode-creditCard')));
      await tester.pumpAndSettle();
      await scrollTo(tester, find.text('Save Income'));
      await tester.tap(find.text('Save Income'));
      await tester.pumpAndSettle();

      final saved = await latestTransaction(db);
      final updatedCard = await (db.select(
        db.creditCards,
      )..where((c) => c.id.equals(card.id))).getSingle();
      expect(saved, isNotNull);
      expect(saved!.type, 'refund');
      expect(saved.paymentSourceType, 'creditCard');
      expect(saved.transactionImpactType, isNull);
      expect(saved.title, 'Card Refund');
      expect(updatedCard.currentOutstanding, 750);
    },
  );
}
