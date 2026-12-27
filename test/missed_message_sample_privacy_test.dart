import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:finarc/core/database/app_database.dart';
import 'package:finarc/features/expenses/data/transaction_engine.dart';
import 'package:finarc/features/pending/data/pending_service.dart';
import 'package:finarc/features/pending/notifications/missed_message_sample_service.dart';
import 'package:finarc/features/pending/notifications/notification_fingerprint.dart';
import 'package:finarc/features/pending/notifications/notification_ingestion_service.dart';
import 'package:finarc/features/pending/notifications/notification_keyword_filter.dart';
import 'package:finarc/features/pending/notifications/notification_local_notifier.dart';
import 'package:finarc/features/pending/notifications/notification_payload.dart';
import 'package:finarc/features/pending/parsing/parsers/generic_bank_sms_parser.dart';
import 'package:finarc/features/pending/parsing/parsers/generic_fallback_parser.dart';
import 'package:finarc/features/pending/parsing/pending_ingestion_service.dart';
import 'package:finarc/features/pending/parsing/transaction_parser_registry.dart';

class _SilentNotifier extends NotificationLocalNotifier {
  @override
  Future<void> showDetected({
    required String title,
    required String body,
    String route = '/pending',
    int? pendingId,
    bool showActions = true,
  }) async {}
}

NotificationDebugEntry _entry({
  String sourceType = 'sms',
  required String decision,
  required String reason,
  String? parseResult,
  String body = 'text',
}) {
  return NotificationDebugEntry(
    receivedAt: DateTime(2026, 12, 27, 10),
    packageName: 'android.sms',
    title: 'Sender',
    bodyPreview: body,
    decision: decision,
    reason: reason,
    sourceType: sourceType,
    result: parseResult ?? reason,
    parseResult: parseResult ?? reason,
  );
}

void main() {
  group('isLearningSample privacy rule', () {
    test('never keeps messages rejected before the financial filter', () {
      for (final reason in [
        'ignored-otp-message',
        'ignored-no-finance-keyword',
        'ignored-package-not-allowlisted',
        'blocked-unknown-sender',
        'blocked-non-transaction-text',
        'blocked-sms-detection-disabled',
        'detection-disabled',
        'rate-limited-notification-burst',
      ]) {
        expect(
          MissedMessageSampleService.isLearningSample(
            _entry(decision: 'ignored', reason: reason),
          ),
          isFalse,
          reason: reason,
        );
      }
    });

    test('ignores finance-sounding wording when the filter did not pass', () {
      // The SMS pipeline logs the sender check before the keyword filter;
      // text like "credit card payment" or "bill due" must not opt it in.
      expect(
        MissedMessageSampleService.isLearningSample(
          _entry(
            decision: 'parsed',
            reason: 'allowed-transactional-sender',
            body: '482913 is the OTP for your credit card payment. Bill due.',
          ),
        ),
        isFalse,
      );
    });

    test('keeps finance messages the parser struggled with', () {
      final kept = [
        _entry(decision: 'parsed', reason: 'parser-no-candidate'),
        _entry(decision: 'parsed', reason: 'confidence-low'),
        _entry(decision: 'parsed', reason: 'parser-failed'),
        _entry(decision: 'duplicate', reason: 'duplicate-ref'),
        _entry(decision: 'ignored', reason: 'future-payment-notice'),
        _entry(decision: 'ignored', reason: 'card-bill-due-paidBillIgnored'),
        _entry(decision: 'duplicate', reason: 'card-payment-mergedIntoPending'),
        _entry(
          sourceType: 'manualPaste',
          decision: 'parsed',
          reason: 'manual-paste-parser-no-candidate',
        ),
      ];
      for (final e in kept) {
        expect(
          MissedMessageSampleService.isLearningSample(e),
          isTrue,
          reason: e.reason,
        );
      }
      expect(
        MissedMessageSampleService.isLearningSample(
          _entry(decision: 'pending-created', reason: 'success'),
        ),
        isFalse,
      );
    });
  });

  test('purge removes samples stored by older versions', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final service = MissedMessageSampleService(db);
    Future<void> insert(String fingerprint, String decision, String reason) =>
        db
            .into(db.missedMessageSamples)
            .insert(
              MissedMessageSamplesCompanion.insert(
                fingerprint: fingerprint,
                sampleType: 'parser_failed',
                sourceType: 'sms',
                packageName: 'android.sms',
                sampleText: '$reason text',
                decision: decision,
                reason: reason,
                parseResult: reason,
                lastSeenAt: DateTime(2026, 12, 1),
              ),
            );
    await insert('a', 'ignored', 'ignored-otp-message');
    await insert('b', 'ignored', 'ignored-no-finance-keyword');
    await insert('c', 'parsed', 'allowed-transactional-sender');
    await insert('d', 'parsed', 'parser-no-candidate');
    await insert('e', 'duplicate', 'duplicate-ref');

    expect(await service.purgeNonLearningSamples(), 3);
    final left = await db.select(db.missedMessageSamples).get();
    expect(left.map((r) => r.reason).toSet(), {
      'parser-no-candidate',
      'duplicate-ref',
    });
    expect(await service.purgeNonLearningSamples(), 0);
  });

  test('release ingestion wiring stores no private message text', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final pendingService = PendingService(db, TransactionEngine(db));
    final samples = MissedMessageSampleService(db);
    final writes = <Future<void>>[];
    final service = NotificationIngestionService(
      database: db,
      pendingIngestionService: PendingIngestionService(
        db,
        pendingService,
        TransactionParserRegistry(
          parsers: [GenericBankSmsParser()],
          fallbackParser: GenericFallbackParser(),
        ),
      ),
      pendingService: pendingService,
      keywordFilter: NotificationKeywordFilter(),
      fingerprint: NotificationFingerprint(),
      localNotifier: _SilentNotifier(),
      isDetectionEnabled: () => true,
      areOptionalNotificationSourcesEnabled: () => true,
      shouldShowDetectionNotifications: () => true,
      // Same wiring as notification_bootstrap_release.dart.
      appendDebug: (e) => writes.add(samples.recordFromDebugEntry(e)),
    );

    final t = DateTime(2026, 12, 27, 10);
    final private = [
      (
        'sms',
        'android.sms',
        'VM-HDFCBK',
        '482913 is your OTP for login. Do not share it with anyone.',
      ),
      (
        'sms',
        'android.sms',
        '+919812345678',
        'hey are we still on for dinner at 8? bring the keys',
      ),
      (
        'appNotification',
        'org.thoughtcrime.securesms',
        'Priya',
        'I moved the rent money, call me when you can',
      ),
      (
        'appNotification',
        'com.google.android.apps.messaging',
        'Mom',
        'Your new door code is 7731',
      ),
    ];
    for (final (i, (source, pkg, sender, body)) in private.indexed) {
      await service.processPayload(
        NotificationPayload(
          packageName: pkg,
          sourceType: source,
          receivedAt: t.add(Duration(minutes: i * 5)),
          sender: source == 'sms' ? sender : null,
          title: sender,
          body: body,
        ),
      );
    }
    await Future.wait(writes);

    final rows = await db.select(db.missedMessageSamples).get();
    expect(rows, isEmpty);
  });
}
