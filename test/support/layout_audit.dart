import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:finarc/core/database/app_database.dart';
import 'package:finarc/core/database/database_providers.dart';
import 'package:finarc/core/router/app_router_release.dart';
import 'package:finarc/main.dart';

/// Loads the app's real fonts. The default test font draws every letter as a
/// full square, which would report overflows no user ever sees.
Future<void> loadAppFonts() async {
  Future<ByteData> file(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());
  final inter = FontLoader('Inter')
    ..addFont(file('assets/fonts/Inter-Variable.ttf'));
  final mono = FontLoader('JetBrainsMono')
    ..addFont(file('assets/fonts/JetBrainsMono-Regular.ttf'))
    ..addFont(file('assets/fonts/JetBrainsMono-Medium.ttf'));
  await Future.wait([inter.load(), mono.load()]);
}

/// Long names and lakh-to-crore amounts, one or more rows for every feature.
Future<void> seedStressData(AppDatabase db) async {
  final now = DateTime.now();
  DateTime ago(int days) => now.subtract(Duration(days: days));

  await db
      .into(db.appSettings)
      .insert(
        AppSettingsCompanion.insert(
          isDarkMode: const Value(true),
          hasCompletedOnboarding: const Value(true),
        ),
      );
  for (final (bank, name, balance) in [
    ('State Bank of India', 'Primary Salary Account', 12384250.75),
    ('Kotak Mahindra Bank', 'Joint Savings Account', 4532100.5),
  ]) {
    await db
        .into(db.bankAccounts)
        .insert(
          BankAccountsCompanion.insert(
            bankName: bank,
            accountName: name,
            accountType: 'savings',
            last4: const Value('4821'),
            currentBalance: Value(balance),
          ),
        );
  }
  await db
      .into(db.cashWallets)
      .insert(
        CashWalletsCompanion.insert(
          walletName: 'Everyday Cash Wallet',
          currentBalance: const Value(134500.5),
        ),
      );
  for (final (bank, name, network) in [
    ('IDFC FIRST Bank', 'Millennia Rewards Platinum', 'mastercard'),
    ('Axis Bank', 'Ace', 'visa'),
  ]) {
    await db
        .into(db.creditCards)
        .insert(
          CreditCardsCompanion.insert(
            bankName: bank,
            nickname: name,
            last4: '7742',
            maskedNumber: '**** **** **** 7742',
            network: Value(network),
            creditLimit: 1500000,
            billingDay: 15,
            dueDay: 3,
            currentOutstanding: const Value(1123480.5),
          ),
        );
  }
  for (var card = 1; card <= 2; card++) {
    await db
        .into(db.cardBills)
        .insert(
          CardBillsCompanion.insert(
            cardId: card,
            billedAmount: 823480.75,
            paidAmount: const Value(12000),
            cycleStartDate: Value(ago(40)),
            cycleEndDate: Value(ago(10)),
            billingDate: Value(ago(10)),
            dueDate: Value(now.add(const Duration(days: 5))),
            status: const Value('partial'),
          ),
        );
  }
  final rows = [
    ('income', 1950000.0, 'Salary credited by employer', 'Salary', 'bank', 20),
    (
      'creditCard',
      124999.5,
      'Amazon Seller Services',
      'Shopping',
      'creditCard',
      1,
    ),
    ('upi', 38000.0, 'Chai Point Koramangala 5th Block', 'Food', 'upi', 1),
    ('bank', 1180000.25, 'House rent and maintenance', 'Rent', 'bank', 5),
    ('cash', 220.0, 'Auto', 'Transport', 'cash', 2),
    ('income', 1850000.0, 'Salary credited by employer', 'Salary', 'bank', 50),
    ('creditCard', 212000.0, 'MakeMyTrip Holidays', 'Travel', 'creditCard', 38),
  ];
  for (final (type, amount, title, category, source, days) in rows) {
    await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            type: type,
            amount: amount,
            title: title,
            category: category,
            transactionDate: ago(days),
            paymentSourceType: source,
            paymentSourceId: 1,
          ),
        );
  }
  for (final party in ['Venkatanarasimha Raju', 'Aman']) {
    await db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            type: 'upi',
            amount: 245000.5,
            title: 'Dinner and flight tickets',
            category: 'Travel',
            transactionDate: ago(3),
            paymentSourceType: 'upi',
            paymentSourceId: 1,
            cashbackAmount: const Value(1200),
            isForOthers: const Value(true),
            recoverableAmount: const Value(243800.5),
            recoverableBaseAmount: const Value(243800.5),
            recoverablePartyName: Value(party),
          ),
        );
  }
  for (final (merchant, source) in [
    ('Reliance Smart Superstore', 'sms'),
    ('Swiggy Instamart', 'notification'),
  ]) {
    await db
        .into(db.pendingTransactions)
        .insert(
          PendingTransactionsCompanion.insert(
            amount: 123456.78,
            merchant: merchant,
            categorySuggestion: 'Groceries',
            paymentSourceTypeSuggestion: 'creditCard',
            paymentSourceIdSuggestion: const Value(1),
            detectedAt: now,
            transactionDate: now,
            sourceType: source,
            rawText:
                'Rs.123456.78 spent on your IDFC FIRST Bank Credit Card ending '
                '7742 at RELIANCE SMART SUPERSTORE. Not you? Call the bank.',
            confidenceScore: 0.92,
          ),
        );
  }
  await db
      .into(db.splitGroups)
      .insert(
        SplitGroupsCompanion.insert(
          name: 'Himachal and Ladakh road trip',
          description: const Value('Fuel, hotels and everything in between'),
        ),
      );
  for (final (name, me) in [
    ('You', true),
    ('Venkatanarasimha Raju', false),
    ('Aman', false),
  ]) {
    await db
        .into(db.splitMembers)
        .insert(
          SplitMembersCompanion.insert(
            groupId: 1,
            name: name,
            isCurrentUser: Value(me),
          ),
        );
  }
  await db
      .into(db.splitExpenses)
      .insert(
        SplitExpensesCompanion.insert(
          groupId: 1,
          title: 'Hotel Mountain View, three nights',
          totalAmount: 345000.75,
          paidByMemberId: 1,
          splitType: 'equal',
          expenseDate: ago(4),
          category: 'Travel',
        ),
      );
  for (var member = 1; member <= 3; member++) {
    await db
        .into(db.splitExpenseShares)
        .insert(
          SplitExpenseSharesCompanion.insert(
            splitExpenseId: 1,
            memberId: member,
            exactAmount: 115000.25,
          ),
        );
  }
  await db
      .into(db.loans)
      .insert(
        LoansCompanion.insert(
          title: 'Home loan for apartment',
          lenderName: 'Housing Development Finance',
          loanType: const Value('home'),
          principalAmount: 12500000,
          currentOutstanding: 11234567.89,
          interestRate: const Value(8.65),
          emiAmount: const Value(112345.67),
          emiDay: const Value(5),
          tenureMonths: const Value(240),
          startDate: Value(ago(300)),
          linkedAccountId: const Value(1),
        ),
      );
  await db
      .into(db.loanPayments)
      .insert(
        LoanPaymentsCompanion.insert(
          loanId: 1,
          amount: 112345.67,
          paymentDate: ago(20),
          paymentSourceType: const Value('bank'),
          paymentSourceId: const Value(1),
        ),
      );
  for (final priority in ['critical', 'info']) {
    await db
        .into(db.alerts)
        .insert(
          AlertsCompanion.insert(
            alertType: 'cardDue',
            title: 'IDFC FIRST Bank bill is due in five days',
            body: 'Pay ₹8,11,480.75 before the due date to avoid late fees.',
            priority: Value(priority),
          ),
        );
  }
}

const auditedRoutes = [
  '/',
  '/expenses',
  '/cards',
  '/split',
  '/profile',
  '/cards/add',
  '/cards/add?editId=1',
  '/cards/1',
  '/cards/1/bills/1',
  '/expenses/add',
  '/expenses/add?forOthers=1',
  '/income/add',
  '/expenses/transaction/2',
  '/expenses/transaction/8',
  '/pending',
  '/pending/paste',
  '/pending/edit/1',
  '/pending/for-others/1',
  '/pending/cashback/1',
  '/pending/success',
  '/notifications/setup',
  '/sms/setup',
  '/sms/recovery',
  '/accounts',
  '/accounts/add?type=bank',
  '/accounts/add?type=cash',
  '/accounts/transfer',
  '/accounts/detail/bank/1',
  '/accounts/detail/cash/1',
  '/accounts/reconcile/bank/1',
  '/loans',
  '/loans/add',
  '/loans/1',
  '/loans/1/edit',
  '/loans/1/pay',
  '/analytics',
  '/dashboard/net-worth-breakdown',
  '/recoverables',
  '/recoverables/person?name=Aman',
  '/alerts',
  '/onboarding',
  '/split/groups/add',
  '/split/groups/1',
  '/split/groups/1/add-expense',
  '/split/groups/1/balances',
  '/split/groups/1/settle',
  '/split/settlement/success',
  '/profile/data-controls',
  '/profile/developer-space',
  '/profile/transaction-import',
  '/profile/transaction-import/paste',
  '/profile/transaction-import/sample-format',
];

class ScreenSpec {
  const ScreenSpec(this.name, this.size, {this.textScale = 1});

  final String name;
  final Size size;
  final double textScale;

  @override
  String toString() =>
      '$name ${size.width.toInt()}x${size.height.toInt()}'
      '${textScale == 1 ? '' : ' font ${textScale}x'}';
}

/// Opens each of [routes] on a [spec] sized screen, scrolls to the end, and
/// returns what doesn't fit: overflows, words broken in the middle, and
/// amounts cut short.
Future<List<String>> auditLayout(
  WidgetTester tester,
  ScreenSpec spec, {
  List<String> routes = auditedRoutes,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = spec.size;
  tester.platformDispatcher.textScaleFactorTestValue = spec.textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  final db = AppDatabase(NativeDatabase.memory());
  await seedStressData(db);

  final problems = <String>{};
  var route = '';
  final oldOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    final text = details.toString();
    final summary = details.exceptionAsString().split('\n').first;
    final where = RegExp(r'/lib/(\S+?\.dart:\d+)').firstMatch(text)?.group(1);
    problems.add('$route: $summary [$where]');
  };

  try {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const FinarcApp(),
      ),
    );
    for (route in routes) {
      appRouterRelease.go(route);
      await _settle(tester);
      _collectCutText(tester, route, problems);
      await _scrollThrough(tester, () {
        _collectCutText(tester, route, problems);
      });
    }
    route = 'teardown';
    appRouterRelease.go('/');
    await _settle(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    await db.close();
  } finally {
    FlutterError.onError = oldOnError;
  }
  return problems.toList();
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

Future<void> _scrollThrough(WidgetTester tester, VoidCallback onStep) async {
  final scrollables = tester
      .stateList<ScrollableState>(find.byType(Scrollable))
      .where(
        (s) =>
            s.mounted && axisDirectionToAxis(s.axisDirection) == Axis.vertical,
      )
      .toList();
  for (final scrollable in scrollables) {
    if (!scrollable.mounted) continue;
    final position = scrollable.position;
    if (!position.hasContentDimensions || !position.hasPixels) continue;
    for (
      var offset = position.pixels;
      offset < position.maxScrollExtent && scrollable.mounted;
    ) {
      offset = math.min(
        offset + math.max(80, position.viewportDimension * 0.8),
        position.maxScrollExtent,
      );
      position.jumpTo(offset);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pump(const Duration(milliseconds: 80));
      onStep();
    }
  }
}

final _amountOnly = RegExp(r'^[+\-−]?\s?₹[\d,]+(\.\d+)?$');

void _collectCutText(WidgetTester tester, String route, Set<String> problems) {
  for (final paragraph
      in tester.allRenderObjects.whereType<RenderParagraph>()) {
    if (!paragraph.attached || !paragraph.hasSize) continue;
    final text = paragraph.text.toPlainText();

    // The longest word is wider than the space, so it breaks in the middle.
    // (Text that ends in "…" without a line limit stays on one line.)
    final wraps =
        paragraph.softWrap &&
        paragraph.maxLines != 1 &&
        !(paragraph.maxLines == null &&
            paragraph.overflow == TextOverflow.ellipsis);
    if (wraps &&
        paragraph.getMinIntrinsicWidth(double.infinity) >
            paragraph.size.width + 0.5) {
      problems.add('$route: word broken in "$text"');
    }
    if (!text.contains('₹')) continue;

    final singleLine = paragraph.maxLines == 1 || !paragraph.softWrap;
    final tooWide =
        singleLine &&
        paragraph.getMaxIntrinsicWidth(double.infinity) >
            paragraph.size.width + 0.5;
    if (paragraph.didExceedMaxLines || tooWide) {
      problems.add('$route: amount cut short "$text"');
    }

    if (_amountOnly.hasMatch(text)) {
      final lines = paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: text.length),
          )
          .map((box) => box.top.round())
          .toSet();
      // Glyphs from a fallback font can sit a few pixels off the line.
      final lineHeight = paragraph.textScaler.scale(
        paragraph.text.style?.fontSize ?? 14,
      );
      if (lines.isNotEmpty &&
          lines.reduce(math.max) - lines.reduce(math.min) > lineHeight * 0.8) {
        problems.add('$route: amount split over two lines "$text"');
      }
    }
  }
}
