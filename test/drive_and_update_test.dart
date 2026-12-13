import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:money_tracker/models/category.dart';
import 'package:money_tracker/models/cloud_backup_payload.dart';
import 'package:money_tracker/models/entry.dart';
import 'package:money_tracker/models/investment.dart';
import 'package:money_tracker/models/wallet.dart';
import 'package:money_tracker/providers/account_provider.dart';
import 'package:money_tracker/providers/notification_provider.dart';
import 'package:money_tracker/providers/update_provider.dart';
import 'package:money_tracker/services/cloud_backup_service.dart';
import 'package:money_tracker/services/google_drive_backup_client.dart';
import 'package:money_tracker/services/notification_service.dart';
import 'package:money_tracker/services/update_service.dart';
import 'package:money_tracker/theme/app_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('CloudBackupPayload', () {
    final fixedDate = DateTime(2026, 11, 20);

    test('v3 JSON round-trip preserves categories, entries, investments & currency',
        () {
      final cat = CategoryModel(
        id: 'custom-cat-1',
        name: 'Crypto',
        icon: 'currency_bitcoin',
        color: '#2D5F4F',
        createdAt: fixedDate,
      );
      final entry = EntryModel(
        id: 'entry-1',
        title: 'Bank FD Profit',
        amount: 12000,
        expectedDate: fixedDate,
        type: 'FD',
        categoryId: 'default_fd',
        createdAt: fixedDate,
        updatedAt: fixedDate,
      );
      final inv = InvestmentModel(
        id: 'inv-1',
        title: 'Sonali Bank FD',
        amount: 500000,
        type: 'FD',
        icon: 'account_balance',
        color: '#1B3A4B',
        investedDate: fixedDate,
        createdAt: fixedDate,
        updatedAt: fixedDate,
      );

      final payload = CloudBackupPayload(
        schemaVersion: 3,
        updatedAt: fixedDate,
        currencyCode: 'USD',
        categories: [cat],
        entries: [entry],
        investments: [inv],
      );

      final decoded = CloudBackupPayload.fromJsonString(payload.toJsonString());
      expect(decoded.schemaVersion, 3);
      expect(decoded.currencyCode, 'USD');
      expect(decoded.categories.length, 1);
      expect(decoded.categories.first.name, 'Crypto');
      expect(decoded.entries.length, 1);
      expect(decoded.entries.first.title, 'Bank FD Profit');
      expect(decoded.investments.length, 1);
      expect(decoded.investments.first.amount, 500000);
    });

    test('parses legacy v2 MoneyTracker JSON export without currency/schemaVersion',
        () {
      final v2Json = jsonEncode({
        'app': 'money_tracker',
        'version': 2,
        'createdAt': fixedDate.toIso8601String(),
        'categories': [
          {
            'id': 'c1',
            'name': 'Dividend',
            'icon': 'trending_up',
            'color': '#42A5F5',
            'created_at': fixedDate.toIso8601String(),
          },
        ],
        'entries': [
          {
            'id': 'e1',
            'title': 'Savings Interest',
            'amount': 3500,
            'expected_date': fixedDate.toIso8601String(),
            'type': 'Savings',
            'created_at': fixedDate.toIso8601String(),
            'updated_at': fixedDate.toIso8601String(),
          },
        ],
      });

      final parsed = CloudBackupPayload.fromJsonString(v2Json);
      expect(parsed.schemaVersion, 2);
      expect(parsed.currencyCode, 'BDT');
      expect(parsed.categories.length, 1);
      expect(parsed.entries.length, 1);
      expect(parsed.investments, isEmpty);
    });

    test('mergeWithLocal deduplicates entries, investments and custom categories',
        () {
      final local = CloudBackupPayload(
        updatedAt: fixedDate,
        currencyCode: 'BDT',
        categories: [
          CategoryModel(
            id: 'local-cat',
            name: 'Rent',
            icon: 'home',
            color: '#1B3A4B',
          ),
        ],
        entries: [
          EntryModel(
            id: 'local-e1',
            title: 'Office Rent',
            amount: 15000,
            expectedDate: fixedDate,
            type: 'Rent',
            categoryId: 'local-cat',
          ),
        ],
        investments: [
          InvestmentModel(
            id: 'local-i1',
            title: '2 Vori Gold',
            amount: 250000,
            type: 'Gold',
            investedDate: fixedDate,
          ),
        ],
      );

      final cloud = CloudBackupPayload(
        updatedAt: fixedDate.add(const Duration(hours: 1)),
        currencyCode: 'USD',
        categories: [
          CategoryModel(
            id: 'cloud-cat',
            name: 'rent',
            icon: 'home',
            color: '#1B3A4B',
          ),
        ],
        entries: [
          EntryModel(
            id: 'cloud-e1',
            title: 'office rent',
            amount: 15000,
            expectedDate: fixedDate,
            type: 'Rent',
            categoryId: 'cloud-cat',
          ),
        ],
        investments: [
          InvestmentModel(
            id: 'cloud-i1',
            title: '2 vori gold',
            amount: 250000,
            type: 'Gold',
            investedDate: fixedDate,
          ),
        ],
      );

      final merged = cloud.mergeWithLocal(local);
      expect(merged.categories.length, 1);
      expect(merged.entries.length, 1);
      expect(merged.investments.length, 1);
      expect(merged.currencyCode, 'USD');
    });

    test('computeContentFingerprint ignores updatedAt and item ordering', () {
      final invA = InvestmentModel(
        id: 'a',
        title: 'FD A',
        amount: 1000,
        type: 'FD',
        investedDate: fixedDate,
        createdAt: fixedDate,
        updatedAt: fixedDate,
      );
      final invB = InvestmentModel(
        id: 'b',
        title: 'Gold B',
        amount: 2000,
        type: 'Gold',
        investedDate: fixedDate,
        createdAt: fixedDate,
        updatedAt: fixedDate,
      );

      final first = CloudBackupPayload(
        updatedAt: fixedDate,
        currencyCode: 'BDT',
        categories: const [],
        entries: const [],
        investments: [invA, invB],
      );
      final second = CloudBackupPayload(
        updatedAt: fixedDate.add(const Duration(days: 5)),
        currencyCode: 'BDT',
        categories: const [],
        entries: const [],
        investments: [invB, invA],
      );

      expect(
        first.computeContentFingerprint(),
        equals(second.computeContentFingerprint()),
      );
    });
  });

  group('GoogleDriveBackupClient', () {
    final samplePayload = CloudBackupPayload(
      updatedAt: DateTime(2026, 11, 21),
      currencyCode: 'BDT',
      categories: const [],
      entries: const [],
      investments: [
        InvestmentModel(
          id: 'inv-1',
          title: 'Savings',
          amount: 50000,
          type: 'Savings',
          investedDate: DateTime(2026, 11, 21),
        ),
      ],
    );

    test('uploadBackup creates multipart when no file exists and patches knownFileId',
        () async {
      final calls = <String>[];
      final mockClient = MockClient((request) async {
        calls.add('${request.method} ${request.url.path}');
        if (request.method == 'GET' && request.url.path == '/drive/v3/files') {
          return http.Response(jsonEncode({'files': []}), 200);
        }
        if (request.method == 'POST' &&
            request.url.path == '/upload/drive/v3/files') {
          return http.Response(jsonEncode({'id': 'drive-file-123'}), 200);
        }
        if (request.method == 'PATCH' &&
            request.url.path == '/upload/drive/v3/files/drive-file-123') {
          return http.Response(jsonEncode({'id': 'drive-file-123'}), 200);
        }
        return http.Response('Not found', 404);
      });

      final client = GoogleDriveBackupClient(client: mockClient);
      final createdId = await client.uploadBackup(
        const {'Authorization': 'Bearer tok'},
        samplePayload,
      );
      expect(createdId, 'drive-file-123');
      expect(calls, contains('POST /upload/drive/v3/files'));

      final patchedId = await client.uploadBackup(
        const {'Authorization': 'Bearer tok'},
        samplePayload,
        knownFileId: 'drive-file-123',
      );
      expect(patchedId, 'drive-file-123');
      expect(calls, contains('PATCH /upload/drive/v3/files/drive-file-123'));
    });

    test('downloadBackup returns parsed payload and fileId', () async {
      final mockClient = MockClient((request) async {
        if (request.url.path == '/drive/v3/files') {
          return http.Response(
            jsonEncode({
              'files': [
                {'id': 'file-99', 'name': GoogleDriveBackupClient.backupFileName}
              ],
            }),
            200,
          );
        }
        if (request.url.path == '/drive/v3/files/file-99') {
          return http.Response(samplePayload.toJsonString(), 200);
        }
        return http.Response('Not found', 404);
      });

      final client = GoogleDriveBackupClient(client: mockClient);
      final res = await client.downloadBackup(
        const {'Authorization': 'Bearer tok'},
      );
      expect(res.fileId, 'file-99');
      expect(res.payload, isNotNull);
      expect(res.payload!.investments.length, 1);
      expect(res.payload!.investments.first.amount, 50000);
    });

    test('throws DriveAuthExpiredException on HTTP 401', () async {
      final mockClient = MockClient(
        (_) async => http.Response('Unauthorized', 401),
      );
      final client = GoogleDriveBackupClient(client: mockClient);

      expect(
        () => client.downloadBackup(const {'Authorization': 'Bearer expired'}),
        throwsA(isA<DriveAuthExpiredException>()),
      );
    });

    test('retries HTTP 503 up to two times before succeeding', () async {
      var attempts = 0;
      final mockClient = MockClient((request) async {
        attempts++;
        if (attempts < 3) {
          return http.Response('Service Unavailable', 503);
        }
        return http.Response(
          jsonEncode({
            'files': [
              {'id': 'recovered-file-1'}
            ],
          }),
          200,
        );
      });

      final client = GoogleDriveBackupClient(
        client: mockClient,
        retryDelays: const [Duration.zero, Duration.zero],
      );
      final ids = await client.listBackupFileIds(
        const {'Authorization': 'Bearer tok'},
      );
      expect(attempts, 3);
      expect(ids, ['recovered-file-1']);
    });

    test('maps HTTP 403 accessNotConfigured JSON error to actionable message',
        () async {
      final mockClient = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'error': {
              'code': 403,
              'message':
                  'Google Drive API has not been used in project 123 before or it is disabled.',
              'errors': [
                {'reason': 'accessNotConfigured'}
              ],
            },
          }),
          403,
        ),
      );
      final client = GoogleDriveBackupClient(
        client: mockClient,
        retryDelays: const [Duration.zero],
      );

      expect(
        () => client.listBackupFileIds(const {'Authorization': 'Bearer tok'}),
        throwsA(
          isA<DriveBackupException>()
              .having((e) => e.statusCode, 'statusCode', 403)
              .having(
                (e) => e.message,
                'message',
                allOf(contains('drive.googleapis.com'), contains('not enabled')),
              ),
        ),
      );
    });

    test('returns clear guidance after repeated HTTP 503 failures', () async {
      var attempts = 0;
      final mockClient = MockClient((_) async {
        attempts++;
        return http.Response('Service Unavailable', 503);
      });
      final client = GoogleDriveBackupClient(
        client: mockClient,
        retryDelays: const [Duration.zero, Duration.zero],
      );

      try {
        await client.listBackupFileIds(const {'Authorization': 'Bearer tok'});
        fail('Expected DriveBackupException');
      } on DriveBackupException catch (e) {
        expect(attempts, 3);
        expect(e.statusCode, 503);
        expect(e.message, contains('HTTP 503'));
        expect(e.message, contains('Google Drive API is enabled'));
      }
    });
  });

  group('UpdateService', () {
    test('compares semantic versions accurately', () {
      expect(UpdateService.isNewerVersion('v3.0.0', '2.1.0+7'), isTrue);
      expect(UpdateService.isNewerVersion('2.1.0', '3.0.0'), isFalse);
      expect(UpdateService.isNewerVersion('v3.0.0', '3.0.0'), isFalse);
    });

    test('parseReleaseNotes strips raw Markdown symbols (#, *, **, `, links)',
        () {
      const md = '''
## What's New in v3.0.0
* **Glassmorphism UI:** Sleek frosted cards with *adaptive* dark contrast.
- Fixed `raw` Markdown and [GitHub Link](https://github.com/naimurhamim).
1. Private Google Drive sync ready.
''';

      final blocks = UpdateService.parseReleaseNotes(md);
      expect(blocks.length, 4);
      expect(blocks[0].kind, ReleaseNoteKind.heading);
      expect(blocks[1].kind, ReleaseNoteKind.bullet);
      expect(blocks[2].kind, ReleaseNoteKind.bullet);
      expect(blocks[3].kind, ReleaseNoteKind.numbered);
      expect(blocks[3].marker, '1.');

      for (final block in blocks) {
        final joined = block.segments.map((s) => s.text).join();
        expect(joined.contains('#'), isFalse);
        expect(joined.contains('*'), isFalse);
        expect(joined.contains('`'), isFalse);
        expect(joined.contains('['), isFalse);
      }

      expect(
        blocks[1].segments.any((s) => s.bold && s.text == 'Glassmorphism UI:'),
        isTrue,
      );
      expect(
        blocks[1].segments.any((s) => s.italic && s.text == 'adaptive'),
        isTrue,
      );
      expect(
        blocks[2].segments.any((s) => s.code && s.text == 'raw'),
        isTrue,
      );
    });
  });

  group('AppColors.adaptiveColor', () {
    test('lifts dark teal/green colors in dark mode and keeps light mode intact',
        () {
      const darkTeal = Color(0xFF1B3A4B);
      const darkGreen = Color(0xFF2D5F4F);

      expect(AppColors.adaptiveColor(darkTeal, false), equals(darkTeal));
      expect(AppColors.adaptiveColor(darkGreen, false), equals(darkGreen));

      final liftedTeal = AppColors.adaptiveColor(darkTeal, true);
      final liftedGreen = AppColors.adaptiveColor(darkGreen, true);

      expect(HSLColor.fromColor(liftedTeal).lightness, greaterThanOrEqualTo(0.62));
      expect(HSLColor.fromColor(liftedGreen).lightness, greaterThanOrEqualTo(0.62));
    });
  });

  group('NotificationService schedule helpers', () {
    test(
        'computeEffectiveScheduleTime preserves future targets and applies 5s grace in same minute',
        () {
      final now = DateTime(2026, 11, 21, 19, 10, 20);

      final future = DateTime(2026, 11, 21, 19, 15);
      expect(
        NotificationService.computeEffectiveScheduleTime(future, now),
        equals(future),
      );

      final sameMinute = DateTime(2026, 11, 21, 19, 10);
      expect(
        NotificationService.computeEffectiveScheduleTime(sameMinute, now),
        equals(now.add(const Duration(seconds: 5))),
      );

      final lateNow = DateTime(2026, 11, 21, 19, 10, 56);
      final lateSameMinute = DateTime(2026, 11, 21, 19, 10);
      expect(
        NotificationService.computeEffectiveScheduleTime(
          lateSameMinute,
          lateNow,
        ),
        equals(lateNow.add(const Duration(seconds: 5))),
      );

      final pastMinute = DateTime(2026, 11, 21, 19, 9);
      expect(
        NotificationService.computeEffectiveScheduleTime(pastMinute, now),
        isNull,
      );
    });

    test('stableNotifId handles UUIDs, short IDs, non-hex IDs, and empty IDs safely',
        () {
      const ids = [
        '550e8400-e29b-41d4-a716-446655440000',
        'e1',
        'legacy_salary_oct',
        '',
      ];
      for (final id in ids) {
        for (var offset = 0; offset < 3; offset++) {
          final generated = NotificationService.stableNotifId(id, offset);
          expect(generated, greaterThan(0));
          expect(generated, lessThanOrEqualTo(0x7FFFFFFF));
          expect(
            generated,
            equals(NotificationService.stableNotifId(id, offset)),
          );
        }
      }
    });

    test('formatHourMinute formats 12-hour clock labels accurately', () {
      expect(NotificationService.formatHourMinute(0, 0), '12:00 AM');
      expect(NotificationService.formatHourMinute(9, 5), '9:05 AM');
      expect(NotificationService.formatHourMinute(12, 30), '12:30 PM');
      expect(NotificationService.formatHourMinute(21, 45), '9:45 PM');
    });
  });

  group('NotificationProvider.generateFromEntries', () {
    test('skips redundant notifyListeners when items are unchanged and notifies on add/receive',
        () {
      final notif = NotificationProvider();
      var notifyCount = 0;
      notif.addListener(() => notifyCount++);

      final now = DateTime.now();
      final tomorrow = DateTime(now.year, now.month, now.day).add(
        const Duration(days: 1),
      );
      final e1 = EntryModel(
        id: 'e-1',
        title: 'Dividend',
        amount: 5000,
        expectedDate: tomorrow,
        type: 'Savings',
      );
      final e2 = EntryModel(
        id: 'e-2',
        title: 'FD Interest',
        amount: 8000,
        expectedDate: tomorrow.add(const Duration(days: 2)),
        type: 'FD',
      );

      notif.generateFromEntries([e1]);
      expect(notifyCount, 1);
      expect(notif.items, hasLength(1));

      // Identical call should NOT emit another notification rebuild.
      notif.generateFromEntries([e1]);
      expect(notifyCount, 1);

      // Adding another upcoming entry notifies immediately.
      notif.generateFromEntries([e1, e2]);
      expect(notifyCount, 2);
      expect(notif.items, hasLength(2));

      // Marking e2 received removes it and notifies once.
      notif.generateFromEntries([e1, e2.copyWith(isReceived: true)]);
      expect(notifyCount, 3);
      expect(notif.items, hasLength(1));
      expect(notif.items.first.entryId, 'e-1');
    });

    test('emits investment validity alerts alongside entry reminders', () {
      final notif = NotificationProvider();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      final matured = InvestmentModel(
        id: 'i-mat',
        title: 'Old Bond',
        amount: 50000,
        type: 'Bond',
        validityDate: today.subtract(const Duration(days: 2)),
      );
      final dueToday = InvestmentModel(
        id: 'i-day',
        title: 'Mature FD',
        amount: 100000,
        type: 'FD',
        validityDate: today,
      );
      final in5Days = InvestmentModel(
        id: 'i-7',
        title: 'Short DPS',
        amount: 20000,
        type: 'DPS',
        validityDate: today.add(const Duration(days: 5)),
      );
      final in20Days = InvestmentModel(
        id: 'i-30',
        title: 'Treasury Bill',
        amount: 80000,
        type: 'Bond',
        validityDate: today.add(const Duration(days: 20)),
      );
      final noDate = InvestmentModel(
        id: 'i-none',
        title: 'Gold',
        amount: 120000,
        type: 'Gold',
      );

      notif.generateFromEntries(
        const [],
        investments: [matured, dueToday, in5Days, in20Days, noDate],
      );

      expect(notif.items, hasLength(4));
      expect(
        notif.items.map((n) => n.type).toSet(),
        equals({'inv_matured', 'inv_today', 'inv_7day', 'inv_30day'}),
      );
      expect(
        notif.items.map((n) => n.entryId).toSet(),
        equals({'inv_i-mat', 'inv_i-day', 'inv_i-7', 'inv_i-30'}),
      );
    });
  });

  group('CloudBackupPayload v4 & Investment Validity Schedules', () {
    test('v4 JSON round-trip preserves wallets & investment validityDate', () {
      final fixedDate = DateTime(2026, 6, 1);
      final maturity = DateTime(2027, 6, 1);
      final inv = InvestmentModel(
        id: 'inv-v4',
        title: 'Sonali FD',
        amount: 300000,
        type: 'FD',
        investedDate: fixedDate,
        validityDate: maturity,
        createdAt: fixedDate,
        updatedAt: fixedDate,
      );
      final wallet = WalletModel(
        id: 'w-v4',
        title: 'Cash Wallet',
        balance: 5200,
        type: 'Cash',
        createdAt: fixedDate,
        updatedAt: fixedDate,
      );

      final payload = CloudBackupPayload(
        schemaVersion: 4,
        updatedAt: fixedDate,
        currencyCode: 'BDT',
        categories: const [],
        entries: const [],
        investments: [inv],
        wallets: [wallet],
      );

      final decoded = CloudBackupPayload.fromJsonString(payload.toJsonString());
      expect(decoded.schemaVersion, 4);
      expect(decoded.investments.single.validityDate, maturity);
      expect(decoded.wallets.single.title, 'Cash Wallet');
      expect(decoded.wallets.single.balance, 5200);
      expect(decoded.computeContentFingerprint(),
          equals(payload.computeContentFingerprint()));

      final modifiedWallet = CloudBackupPayload(
        schemaVersion: 4,
        updatedAt: fixedDate,
        currencyCode: 'BDT',
        categories: const [],
        entries: const [],
        investments: [inv],
        wallets: [wallet.copyWith(balance: 4000, updatedAt: fixedDate)],
      );
      expect(modifiedWallet.computeContentFingerprint(),
          isNot(equals(payload.computeContentFingerprint())));
    });

    test('mergeWithLocal deduplicates wallets across cloud and local backups',
        () {
      final fixedDate = DateTime(2026, 6, 1);
      final local = CloudBackupPayload(
        updatedAt: fixedDate,
        currencyCode: 'BDT',
        categories: const [],
        entries: const [],
        investments: const [],
        wallets: [
          WalletModel(
            id: 'local-w1',
            title: 'My Bank',
            balance: 15000,
            type: 'Bank',
          ),
        ],
      );
      final cloud = CloudBackupPayload(
        updatedAt: fixedDate.add(const Duration(minutes: 5)),
        currencyCode: 'BDT',
        categories: const [],
        entries: const [],
        investments: const [],
        wallets: [
          WalletModel(
            id: 'cloud-w1',
            title: 'my bank',
            balance: 15000,
            type: 'bank',
          ),
          WalletModel(
            id: 'cloud-w2',
            title: 'bKash',
            balance: 2500,
            type: 'bKash',
          ),
        ],
      );

      final merged = cloud.mergeWithLocal(local);
      expect(merged.wallets, hasLength(2));
    });

    test('buildInvestmentValiditySchedules builds 30d/7d/0d alerts & avoids entry IDs',
        () {
      final now = DateTime(2026, 5, 1, 8, 0);
      final farMaturity = InvestmentModel(
        id: 'inv-far',
        title: '1Y FD',
        amount: 100000,
        type: 'FD',
        validityDate: DateTime(2026, 6, 15),
      );
      final nearMaturity = InvestmentModel(
        id: 'inv-near',
        title: 'Near Bond',
        amount: 50000,
        type: 'Bond',
        validityDate: DateTime(2026, 5, 15), // 14d out -> 7d & 0d only
      );
      final matured = InvestmentModel(
        id: 'inv-old',
        title: 'Past FD',
        amount: 20000,
        type: 'FD',
        validityDate: DateTime(2026, 4, 20),
      );
      final undated = InvestmentModel(
        id: 'inv-nodate',
        title: 'Gold',
        amount: 70000,
        type: 'Gold',
      );

      final schedules = NotificationService.buildInvestmentValiditySchedules(
        [farMaturity, nearMaturity, matured, undated],
        now: now,
        reminderHour: 9,
        reminderMinute: 30,
      );

      // inv-far -> 3 alerts (May 16, Jun 8, Jun 15)
      // inv-near -> 2 alerts (May 8, May 15)
      expect(schedules, hasLength(5));
      expect(schedules.every((s) => s.scheduledAt.hour == 9 && s.scheduledAt.minute == 30), isTrue);

      final entryId = NotificationService.stableNotifId('inv-far', 0);
      final invId = NotificationService.stableInvestmentNotifId('inv-far', 0);
      expect(invId, isNot(equals(entryId)));
      expect(invId, greaterThanOrEqualTo(400000000));
    });
  });

  group('UpdateService.parseReleasePayload & UpdateProvider', () {
    test('parseReleasePayload extracts APK download URL & skips older/equal versions',
        () {
      final jsonBody = jsonEncode({
        'tag_name': 'v3.2.0',
        'body': '## Changes\n- Added Assets hub',
        'html_url': 'https://github.com/naimurhamim/income-timeline-tracker-app/releases/tag/v3.2.0',
        'assets': [
          {
            'browser_download_url':
                'https://github.com/naimurhamim/income-timeline-tracker-app/releases/download/v3.2.0/app-release.apk',
          },
        ],
      });

      final info = UpdateService.parseReleasePayload(
        jsonBody,
        currentVersion: '3.1.0',
      );
      expect(info, isNotNull);
      expect(info!.latestVersion, '3.2.0');
      expect(info.downloadUrl, endsWith('.apk'));

      expect(
        UpdateService.parseReleasePayload(jsonBody, currentVersion: '3.2.0'),
        isNull,
      );
      expect(
        UpdateService.parseReleasePayload(jsonBody, currentVersion: '3.3.0'),
        isNull,
      );
    });

    test('UpdateProvider manages launch popup, top banner & one-time alert version',
        () async {
      SharedPreferences.setMockInitialValues({});
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'tag_name': 'v3.2.0',
            'body': '- Big update',
            'html_url': 'https://github.com/example/releases/v3.2.0',
            'assets': const [],
          }),
          200,
        ),
      );

      final provider = UpdateProvider(
        httpClient: client,
        currentVersionOverride: '3.1.0',
      );
      addTearDown(provider.dispose);

      await provider.checkSilently();
      expect(provider.hasUpdate, isTrue);
      expect(provider.showTopBanner, isTrue);
      expect(provider.shouldShowLaunchPopup, isTrue);
      expect(provider.availableUpdate!.latestVersion, '3.2.0');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('last_notified_update_version_v1'), '3.2.0');

      provider.markLaunchPopupShown();
      expect(provider.shouldShowLaunchPopup, isFalse);

      provider.dismissTopBanner();
      expect(provider.showTopBanner, isFalse);
      expect(provider.hasUpdate, isTrue);

      provider.markUpToDate();
      expect(provider.hasUpdate, isFalse);
    });

    test('recordFoundUpdate updates banner state and suppresses duplicate launch popup',
        () {
      final provider = UpdateProvider(currentVersionOverride: '3.1.2');
      addTearDown(provider.dispose);

      const info = AppUpdateInfo(
        currentVersion: '3.1.2',
        latestVersion: '3.1.3',
        notes: '- In-app updater',
        downloadUrl: 'https://example.com/H-AssetFlow-v3.1.3.apk',
        releasePageUrl: 'https://github.com/naimurhamim/income-timeline-tracker-app/releases/tag/v3.1.3',
      );

      provider.recordFoundUpdate(info);
      expect(provider.hasUpdate, isTrue);
      expect(provider.showTopBanner, isTrue);
      expect(provider.shouldShowLaunchPopup, isFalse);
      expect(provider.availableUpdate!.latestVersion, '3.1.3');
    });
  });

  group('UpdateService in-app APK downloader & ABI selector', () {
    test('isDirectApkUrl detects APK URLs cleanly', () {
      expect(
        UpdateService.isDirectApkUrl(
          'https://github.com/naimurhamim/income-timeline-tracker-app/releases/download/v3.1.3/H-AssetFlow-v3.1.3.apk',
        ),
        isTrue,
      );
      expect(
        UpdateService.isDirectApkUrl('https://example.com/app.APK?token=abc'),
        isTrue,
      );
      expect(
        UpdateService.isDirectApkUrl(
          'https://github.com/naimurhamim/income-timeline-tracker-app/releases/latest',
        ),
        isFalse,
      );
    });

    test('selectPreferredApkUrl picks ABI match, then universal, arm64-v8a, first APK, or fallback',
        () {
      const fallback =
          'https://github.com/naimurhamim/income-timeline-tracker-app/releases/latest';

      final withUniversal = [
        {
          'name': 'H-AssetFlow-arm64-v8a.apk',
          'browser_download_url': 'https://example.com/arm64.apk',
        },
        {
          'name': 'H-AssetFlow-universal.apk',
          'browser_download_url': 'https://example.com/universal.apk',
        },
      ];
      expect(
        UpdateService.selectPreferredApkUrl(
          withUniversal,
          fallbackUrl: fallback,
        ),
        'https://example.com/universal.apk',
      );

      final withArm64 = [
        {
          'name': 'H-AssetFlow-armeabi-v7a.apk',
          'browser_download_url': 'https://example.com/v7a.apk',
        },
        {
          'name': 'H-AssetFlow-arm64-v8a.apk',
          'browser_download_url': 'https://example.com/arm64.apk',
        },
      ];
      expect(
        UpdateService.selectPreferredApkUrl(withArm64, fallbackUrl: fallback),
        'https://example.com/arm64.apk',
      );

      final splitAssets = [
        {
          'name': 'H-AssetFlow-v3.1.3-arm64-v8a.apk',
          'browser_download_url': 'https://example.com/split-arm64.apk',
        },
        {
          'name': 'H-AssetFlow-v3.1.3-armeabi-v7a.apk',
          'browser_download_url': 'https://example.com/split-v7a.apk',
        },
        {
          'name': 'H-AssetFlow-v3.1.3-x86_64.apk',
          'browser_download_url': 'https://example.com/split-x86_64.apk',
        },
      ];
      expect(
        UpdateService.selectPreferredApkUrl(
          splitAssets,
          fallbackUrl: fallback,
          supportedAbis: const ['armeabi-v7a', 'armeabi'],
        ),
        'https://example.com/split-v7a.apk',
      );
      expect(
        UpdateService.selectPreferredApkUrl(
          splitAssets,
          fallbackUrl: fallback,
          supportedAbis: const ['x86_64'],
        ),
        'https://example.com/split-x86_64.apk',
      );
      expect(
        UpdateService.selectPreferredApkUrl(
          splitAssets,
          fallbackUrl: fallback,
          supportedAbis: const ['arm64-v8a'],
        ),
        'https://example.com/split-arm64.apk',
      );

      expect(
        UpdateService.selectPreferredApkUrl(
          [
            {
              'name': 'notes.txt',
              'browser_download_url': 'https://example.com/notes.txt',
            },
          ],
          fallbackUrl: fallback,
        ),
        fallback,
      );
    });

    test('downloadApkToFile streams chunks, reports progress, and cleans temp part',
        () async {
      final tmpDir = await Directory.systemTemp.createTemp('hassetflow_dl_');
      addTearDown(() async {
        if (tmpDir.existsSync()) await tmpDir.delete(recursive: true);
      });

      final payload = List<int>.generate(4096, (i) => i % 251);
      final client = MockClient.streaming((request, _) async {
        final stream = Stream<List<int>>.fromIterable([
          payload.sublist(0, 1500),
          payload.sublist(1500),
        ]);
        return http.StreamedResponse(
          stream,
          200,
          contentLength: payload.length,
        );
      });

      final progressEvents = <(int, int)>[];
      final dest = File('${tmpDir.path}${Platform.pathSeparator}update.apk');
      final saved = await UpdateService.downloadApkToFile(
        url: 'https://example.com/update.apk',
        destination: dest,
        client: client,
        onProgress: (received, total) => progressEvents.add((received, total)),
      );

      expect(saved.existsSync(), isTrue);
      expect(saved.readAsBytesSync(), payload);
      expect(File('${dest.path}.part').existsSync(), isFalse);
      expect(progressEvents.last, (payload.length, payload.length));
    });

    test('downloadApkToFile deletes partial file when cancelled mid-stream',
        () async {
      final tmpDir =
          await Directory.systemTemp.createTemp('hassetflow_cancel_');
      addTearDown(() async {
        if (tmpDir.existsSync()) await tmpDir.delete(recursive: true);
      });

      var cancelFlag = false;
      final client = MockClient.streaming((_, _) async {
        final stream = Stream<List<int>>.fromIterable([
          [1, 2, 3, 4],
          [5, 6, 7, 8],
        ]);
        return http.StreamedResponse(stream, 200, contentLength: 8);
      });

      final dest = File('${tmpDir.path}${Platform.pathSeparator}cancelled.apk');
      await expectLater(
        () => UpdateService.downloadApkToFile(
          url: 'https://example.com/update.apk',
          destination: dest,
          client: client,
          onProgress: (received, _) {
            if (received > 0) cancelFlag = true;
          },
          isCancelled: () => cancelFlag,
        ),
        throwsA(isA<DownloadCancelledException>()),
      );

      expect(dest.existsSync(), isFalse);
      expect(File('${dest.path}.part').existsSync(), isFalse);
    });
  });

  group('AccountProvider non-intrusive onboarding', () {
    test('does not auto-sign-in new users and remembers dismissed backup reminder',
        () async {
      SharedPreferences.setMockInitialValues({});
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final account = AccountProvider(service: CloudBackupService());
      addTearDown(account.dispose);

      await account.init();
      expect(account.isAvailable, isTrue);
      expect(account.isSignedIn, isFalse);
      expect(account.showSignInReminder, isTrue);

      await account.dismissSignInReminder();
      expect(account.showSignInReminder, isFalse);

      final accountSecondLaunch = AccountProvider(service: CloudBackupService());
      addTearDown(accountSecondLaunch.dispose);
      await accountSecondLaunch.init();
      expect(accountSecondLaunch.showSignInReminder, isFalse);
    });
  });
}
