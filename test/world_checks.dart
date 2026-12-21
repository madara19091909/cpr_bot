import 'dart:convert';
import 'package:damarccrr/community.dart';
import 'dart:io';
import 'package:damarccrr/admin_worlds.dart';
import 'package:damarccrr/data.dart';
import 'package:damarccrr/journeys.dart';
import 'package:damarccrr/ork.dart';
import 'package:damarccrr/pocket.dart';
import 'package:damarccrr/world_view.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'ui_checks.dart';

FakeStore worldFixture() {
  final s = FakeStore();
  final now = DateTime.now().millisecondsSinceEpoch;
  final board = <String, dynamic>{
    'api': 1,
    'rev': 9,
    'counts': {'overworld': 6, 'nether': 0, 'the_end': 2},
    'locks': {
      'nether': {'reason': 'صيانة طريق البوابات', 'until': now + 25 * 60000},
    },
    'effects': [
      {
        'key': 'e8',
        'target': 'overworld',
        'fx': 'haste',
        'level': 2,
        'particles': false,
        'until': now + 45 * 60000,
      },
      {
        'key': 'e9',
        'target': 'the_end',
        'fx': 'slow_falling',
        'level': 1,
        'particles': true,
        'until': 0,
      },
    ],
  };
  final home = {'dim': 'overworld', 'x': 120, 'y': 76, 'z': -84};
  s.values.addAll({
    'snapshot/at': now,
    'snapshot/worldRoster': [
      {'name': 'DamarCraft', 'spot': home},
    ],
    'snapshot/worldOps': {
      ...board,
      'ready': true,
      'held': true,
      'home': home,
      'returned': 3,
      'waiting': 0,
      'failed': 0,
      'effects': [
        ...board['effects'],
        {
          'key': 'e4',
          'target': 'player',
          'name': 'DamarCraft',
          'fx': 'speed',
          'level': 1,
          'particles': false,
          'until': now + 16 * 60000,
        },
      ],
      'history': [
        {'at': now, 'text': 'إغلاق النذر'},
      ],
    },
    'bankPulse': {'version': 3, 'at': now, 'online': 8, 'worlds': board},
    for (final entry in obj(s.values['community']).entries)
      'community/${entry.key}': entry.value,
  });
  return s;
}

class _ControlStore extends FakeStore {
  String state = 'done';
  @override
  DatabaseReference ref(String path) => _ControlRef(this, path);
}

class _ControlRef extends TestRef {
  _ControlRef(super.s, super.path);
  @override
  DatabaseReference push() => _ControlRef(s, '$path/zy');
  @override
  Stream<DatabaseEvent> get onValue async* {
    final req = obj(s.values[path]);
    yield Event(Snap(key, req));
    yield Event(Snap(key, {...req, 'state': 'running'}));
    yield Event(
      Snap(key, {...req, 'text': 'another request', 'state': 'done'}),
    );
    yield Event(
      Snap(key, {...req, 'state': (s as _ControlStore).state, 'result': 'ack'}),
    );
  }
}

void worldChecks() {
  // Flutter tests have no Android host. Simulate a missing host directory by default.
  // Storage tests and screenshot fixtures use real temporary directories.
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          Pocket.bridge,
          (call) async => call.method == 'localDirectory' ? null : false,
        );
  });
  test('Member agenda filters ended records and sorts across both paths', () {
    final entries = nextActivities(
      {
        'a': {'title': 'later', 'until': 99},
        'b': {'title': 'already ended', 'until': 40},
        'bad': {'title': 'broken', 'until': '123'},
      },
      {
        'a': {'title': 'first', 'until': 49},
      },
      40,
    );
    expect(entries.map((e) => e.kind), ['polls', 'events']);
    expect(memberCountdown(60001), contains('2 د'));
    expect(memberCountdown(-1), 'انتهى');
  });
  test(
    'The five presets use allowed server names, valid times and effect levels',
    () {
      expect(effectPresets.length, 5);
      for (final rule in effectPresets.values) {
        expect(buffs, contains(rule.$1));
        expect(rule.$3, inInclusiveRange(1, buffs[rule.$1]!.$3));
        expect(['all', 'overworld', 'nether', 'the_end'], contains(rule.$2));
        expect([5, 15, 60], contains(rule.$4));
      }
    },
  );
  testWidgets(
    'Member hub prioritized event opens a real entry, no admin queries',
    (t) async {
      screen(t, 320, 810);
      final s = worldFixture()..values['roles/u1'] = 'member';
      final now = DateTime.now().millisecondsSinceEpoch;
      s.values['events'] = {
        'a': {'title': 'أقرب فعالية', 'until': now + 600000},
        'b': {'title': 'حفل البناء', 'until': now + 720000},
      };
      s.values['polls'] = {
        'c': {'title': 'تصويت منتهي', 'until': now - 1},
      };
      await t.pumpWidget(frame(Scaffold(body: PersonalHub(s)), scale: 1.15));
      await t.pumpAndSettle();
      expect(find.text('تصويت منتهي'), findsNothing);
      await t.ensureVisible(find.text('أقرب فعالية'));
      await t.pumpAndSettle();
      await t.tap(find.text('أقرب فعالية'));
      await t.pumpAndSettle();
      expect(
        t.getTopLeft(find.text('أقرب فعالية')).dy,
        lessThan(t.getTopLeft(find.text('حفل البناء')).dy),
      );
      expect(s.reads.containsKey('snapshot'), false);
      expect(s.writes, isEmpty);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Player can open mailbox without loading listings; favorite filter can be cleared',
    (t) async {
      screen(t, 360);
      final s = worldFixture();
      await t.pumpWidget(frame(Scaffold(body: MarketPage(s, start: 2))));
      await t.pumpAndSettle();
      expect(s.reads['ork/market'], isNull);
      expect(find.text('الصندوق الأزرق مرتبط'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(frame(Scaffold(body: MarketPage(s, favorites: true))));
      await t.pumpAndSettle();
      expect(find.byTooltip('عرض الكل'), findsOneWidget);
      await t.tap(find.byTooltip('عرض الكل'));
      await t.pumpAndSettle();
      expect(find.byTooltip('المفضلة فقط'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('The wallet privacy preference is restored from local storage', (
    t,
  ) async {
    screen(t, 350);
    final tmp = await t.runAsync(
      () => Directory.systemTemp.createTemp('wallet'),
    );
    late Pocket book;
    await t.runAsync(() async {
      book = Pocket('u1', folder: tmp);
      await book.ready;
      await book.toggle('settings', 'balanceHidden');
    });
    await t.pumpWidget(
      frame(Scaffold(body: WalletCard(const {'balance': 713}, storage: book))),
    );
    await t.pumpAndSettle();
    expect(find.text('7.13 ORK'), findsNothing);
    expect(find.byTooltip('إظهار الرصيد'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.runAsync(() => tmp!.delete(recursive: true));
  });

  test(
    'World jobs require current permission and a fresh server clock',
    () async {
      final s = _ControlStore(), now = DateTime.now().millisecondsSinceEpoch;
      await expectLater(
        worldRequest(s, {'op': 'openAll'}, 2, now - 30001),
        throwsStateError,
      );
      s.values['roles/u1'] = 'member';
      await expectLater(
        worldRequest(s, {'op': 'openAll'}, 2, now),
        throwsStateError,
      );
      expect(s.writes, isEmpty);
    },
  );
  test(
    'A write, a running job or another result cannot impersonate the receipt',
    () async {
      final s = _ControlStore(), now = DateTime.now().millisecondsSinceEpoch;
      for (final state in ['failed', 'done']) {
        s.state = state;
        final result = await worldRequest(
          s,
          {'op': 'lock', 'dim': 'the_end', 'reason': 'صيانة', 'minutes': 60},
          9,
          now,
        );
        expect(result['state'], state);
        expect(result['result'], 'ack');
        final job = obj(s.values['jobs/zy']);
        expect(job['kind'], 'observerAction');
        expect(job['state'], 'pending');
        final cmd = str(job['text']);
        expect(cmd, startsWith('worlds/1 '));
        expect(jsonDecode(cmd.substring(9)), {
          'op': 'lock',
          'dim': 'the_end',
          'minutes': 60,
          'reason': 'صيانة',
          'rev': 9,
          'seenAt': now,
        });
      }
    },
  );
  test(
    'Local records survive reopening, are serialized and isolated by UID',
    () async {
      final tmp = await Directory.systemTemp.createTemp('worldRecords');
      try {
        final p = Pocket('one', folder: tmp);
        await Future.wait([
          p.toggle('saved', 'a'),
          p.toggle('watch', 'b'),
          p.toggle('saved', 'c'),
        ]);
        await expectLater(
          p.edit((_) => throw const FormatException()),
          throwsFormatException,
        );
        await p.toggle('saved', 'a');
        final a = Pocket('one', folder: tmp), b = Pocket('other', folder: tmp);
        await Future.wait([a.ready, b.ready]);
        expect(a.list('saved'), ['c']);
        expect(a.list('watch'), ['b']);
        expect(b.list('saved'), isEmpty);
        expect(await tmp.list().length, 1);
      } finally {
        await tmp.delete(recursive: true);
      }
    },
  );
  test('Travel coordinates handle minus signs, Arabic digits and the End', () {
    expect(axis('−١٩'), -19);
    expect(axis('٣٫٥'), isNull);
    expect(portalProjection('overworld', -1, 79), (-1, 9));
    expect(portalProjection('nether', -2, 11), (-16, 88));
    expect(portalProjection('the_end', 4, 18), isNull);
    expect(measured({'seconds': 181}, 'seconds'), 3);
    expect(measured({}, 'placed'), isNull);
    expect(buffs.length, 12);
  });
  test('Price per item uses table pack, stored lot or loose units', () {
    final rows = ListingIndex({
      'u': {'price': 100, 'item': 'stone', 'count': 64},
      'v': {
        'price': 200,
        'item': 'LR123456789012',
        'asset': {'amount': 8},
        'count': 1,
      },
      'w': {
        'price': 80,
        'item': 'stone',
        'table': true,
        'asset': {'amount': 16},
        'count': 4,
      },
    }, {}).select(auction: false, sort: ListingOrder.perItem);
    expect(rows.map((e) => e.key), ['w', 'v', 'u']);
    expect(perPurchase({'ends': 15, 'count': 3}), 3);
    expect(perItemLabel(rows.first.value), contains('0.05'));
  });

  testWidgets(
    'World cards display public fields without requesting admin nodes',
    (t) async {
      screen(t, 320, 850);
      final s = worldFixture()..values['roles/u1'] = 'member';
      await t.pumpWidget(frame(shell(s), scale: 1.15));
      await t.pumpAndSettle();
      await tab(t, 'النادي');
      expect(find.byType(WorldDeck), findsOneWidget);
      expect(find.byTooltip('لوحة الإدارة'), findsNothing);
      await t.ensureVisible(find.text('النذر'));
      await t.pumpAndSettle();
      await t.tap(find.text('النذر'));
      await t.pumpAndSettle();
      expect(find.text('صيانة طريق البوابات'), findsOneWidget);
      expect(s.reads.keys.any((path) => path.startsWith('snapshot')), false);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Administration opens through the guarded drawer and can review an effect',
    (t) async {
      screen(t, 320, 780);
      final s = worldFixture();
      await t.pumpWidget(frame(shell(s, admin: true), scale: 1.12));
      await t.pumpAndSettle();
      Future<void> touch(String text) async {
        final f = find.text(text);
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await t.tap(find.byTooltip('لوحة الإدارة'));
      await t.pumpAndSettle();
      final before = [...s.writes];
      expect(before, ['directory/u1', 'joined/u1']);
      await touch('العوالم والتأثيرات');
      expect(find.text('فتح العالم'), findsOneWidget);
      await touch('التأثيرات');
      await touch('إضافة تأثير');
      await touch('استكشاف النذر');
      await touch('مراجعة الطلب');
      expect(find.textContaining('مقاومة النار'), findsOneWidget);
      expect(find.text('تفعيل التأثير؟'), findsOneWidget);
      expect(s.writes, before);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Stale snapshot disables admin submission regardless of local role',
    (t) async {
      screen(t, 375);
      final s = worldFixture()..values['snapshot/at'] = 12;
      await t.pumpWidget(frame(Scaffold(body: WorldConsole(s))));
      await t.pumpAndSettle();
      expect(find.textContaining('انقطع تحديث الجسر'), findsOneWidget);
      expect(
        t
            .widget<FilledButton>(
              find.ancestor(
                of: find.text('فتح العالم'),
                matching: find.bySubtype<FilledButton>(),
              ),
            )
            .onPressed,
        isNull,
      );
      expect(s.writes, isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );
}
