import 'dart:async';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:finarc/core/database/app_database.dart';
import 'package:finarc/core/database/database_providers.dart';
import 'package:finarc/features/cards/data/cards_providers.dart';
import 'package:finarc/features/cards/data/nfc_card_service.dart';
import 'package:finarc/features/cards/presentation/add_card_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> pumpScreen(WidgetTester tester, AddCardScreen screen) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Stands in for the Android side. Each scan takes the next of [scans]: a
  /// map is a card, a string is an error code, null waits until cancelled.
  List<String> mockNfc(
    WidgetTester tester, {
    String Function()? status,
    List<Object?> scans = const [],
  }) {
    final calls = <String>[];
    final queue = [...scans];
    Completer<Object?>? waiting;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      NfcCardService.channel,
      (call) async {
        calls.add(call.method);
        switch (call.method) {
          case 'status':
            return status?.call() ?? 'ready';
          case 'startScan':
            final next = queue.isEmpty ? null : queue.removeAt(0);
            if (next is String) throw PlatformException(code: next);
            if (next != null) return next;
            return (waiting = Completer<Object?>()).future;
          case 'stopScan':
            waiting?.complete(null);
            waiting = null;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        NfcCardService.channel,
        null,
      ),
    );
    return calls;
  }

  const mastercard = {
    'first6': '555555',
    'last4': '4444',
    'network': 'mastercard',
    'isDebit': false,
  };

  String fieldText(WidgetTester tester, String label) => tester
      .widget<TextFormField>(find.widgetWithText(TextFormField, label))
      .controller!
      .text;

  testWidgets('phones without NFC are not offered the tap', (tester) async {
    await pumpScreen(tester, const AddCardScreen());
    expect(find.text('Add Card'), findsOneWidget);
    expect(find.text('Tap Card to Fill'), findsNothing);
  });

  testWidgets('tapping a card fills in its digits and type', (tester) async {
    mockNfc(tester, scans: [mastercard]);
    await pumpScreen(tester, const AddCardScreen());

    await tester.tap(find.text('Tap Card to Fill'));
    await tester.pumpAndSettle();

    expect(find.text('Hold your card to the phone'), findsNothing);
    expect(find.textContaining('Read •••• 4444'), findsOneWidget);
    expect(fieldText(tester, 'First 6 digits (optional)'), '555555');
    expect(fieldText(tester, 'Last 4 digits'), '4444');
    expect(find.text('Mastercard'), findsOneWidget);
    expect(find.text('Read from your card'), findsOneWidget);
  });

  testWidgets('a debit card is pointed to bank accounts', (tester) async {
    mockNfc(
      tester,
      scans: [
        {...mastercard, 'isDebit': true},
      ],
    );
    await pumpScreen(tester, const AddCardScreen());
    await tester.tap(find.text('Tap Card to Fill'));
    await tester.pumpAndSettle();
    expect(find.textContaining('looks like a debit card'), findsOneWidget);
  });

  testWidgets('a card moved too soon keeps scanning', (tester) async {
    final calls = mockNfc(tester, scans: ['moved', null]);
    await pumpScreen(tester, const AddCardScreen());
    await tester.tap(find.text('Tap Card to Fill'));
    await tester.pumpAndSettle();

    expect(find.text('Almost. Hold it still'), findsOneWidget);
    expect(calls.where((c) => c == 'startScan'), hasLength(2));

    await tester.tap(find.text('Type It Instead'));
    await tester.pumpAndSettle();
    expect(calls.last, 'stopScan');
    expect(fieldText(tester, 'Last 4 digits'), isEmpty);
  });

  testWidgets('an unreadable card can be tried again', (tester) async {
    mockNfc(tester, scans: ['unreadable', mastercard]);
    await pumpScreen(tester, const AddCardScreen());
    await tester.tap(find.text('Tap Card to Fill'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't read this card"), findsOneWidget);

    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();
    expect(fieldText(tester, 'Last 4 digits'), '4444');
  });

  testWidgets('NFC turned on in settings resumes the scan', (tester) async {
    var status = 'disabled';
    final calls = mockNfc(tester, status: () => status, scans: [mastercard]);
    await pumpScreen(tester, const AddCardScreen());
    await tester.tap(find.text('Tap Card to Fill'));
    await tester.pumpAndSettle();
    expect(find.text('NFC is off'), findsOneWidget);
    expect(calls, isNot(contains('startScan')));

    await tester.tap(find.text('Open NFC Settings'));
    await tester.pumpAndSettle();
    expect(calls, contains('openSettings'));

    status = 'ready';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(fieldText(tester, 'Last 4 digits'), '4444');
  });

  testWidgets('editing a card preloads and saves card details', (tester) async {
    final cardId = await db
        .into(db.creditCards)
        .insert(
          CreditCardsCompanion.insert(
            bankName: 'HDFC',
            nickname: 'Primary',
            last4: '1111',
            maskedNumber: '**** **** **** 1111',
            network: const Value(CardNetwork.visa),
            creditLimit: 100000,
            billingDay: 10,
            dueDay: 25,
            currentOutstanding: const Value(5000),
          ),
        );

    await pumpScreen(tester, AddCardScreen(editId: cardId));

    expect(find.text('Edit Card'), findsOneWidget);
    expect(find.text('Primary'), findsOneWidget);
    expect(find.text('1111'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Bank name'),
      'ICICI',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Card nickname'),
      'Platinum',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Last 4 digits'),
      '4321',
    );
    await tester.scrollUntilVisible(
      find.text('Save Changes'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    final updated = await (db.select(
      db.creditCards,
    )..where((card) => card.id.equals(cardId))).getSingle();
    expect(updated.bankName, 'ICICI');
    expect(updated.nickname, 'Platinum');
    expect(updated.last4, '4321');
    expect(updated.maskedNumber, '**** **** **** 4321');
  });
}
