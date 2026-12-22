import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:damarccrr/admin_rally.dart';
import 'package:damarccrr/admin_worlds.dart';
import 'package:damarccrr/data.dart';
import 'package:damarccrr/operations.dart';
import 'package:damarccrr/rally.dart';
import 'package:damarccrr/rally_model.dart';
import 'package:damarccrr/team_poster.dart';
import 'ui_checks.dart';
import 'world_checks.dart';

class RallyStore extends FakeStore {
  @override
  DatabaseReference ref(String path) => RallyRef(this, path);
  @override
  Stream<DatabaseEvent> get connection async* {
    yield Event(Snap('connected', true));
  }

  @override
  Future<void> send(String name, String text, String? reply) =>
      ref('community/new').set({'name': name, 'uid': uid, 'text': text});
}

class RallyRef extends TestRef {
  RallyRef(super.s, super.path);
  @override
  DatabaseReference push() => RallyRef(s, '$path/zy');
  @override
  Stream<DatabaseEvent> get onValue {
    if (!path.startsWith('jobs/')) return super.onValue;
    final v = obj(s.values[path]);
    return Stream.fromIterable([
      Event(Snap(key, v)),
      Event(Snap(key, {...v, 'state': 'done', 'result': 'استلمنا الطلب'})),
    ]);
  }
}

RallyStore rallyFixture({
  String kind = 'beacon',
  String phase = 'running',
  bool blank = false,
}) {
  final s = RallyStore()..values.addAll(worldFixture().values);
  final time = DateTime.now(),
      now = time.millisecondsSinceEpoch,
      plan = plans[kind]!;
  final counts =
      phase == 'won'
          ? plan.targets
          : kind == 'beacon'
          ? [120, 32, 10]
          : plan.targets.map((v) => (v * .75).round()).toList();
  final percent =
      phase == 'won'
          ? 100
          : kind == 'beacon'
          ? 72
          : 75;
  final b = <String, dynamic>{
    'api': 1,
    'ready': true,
    'rev': 18,
    'battle': true,
    if (!blank)
      'round': {
        'id': 8,
        'kind': kind,
        'phase': phase,
        'goals': plan.targets,
        'counts': counts,
        'percent': percent,
        'people': 6,
        'players': 6,
        'minutes': 60,
        'start': now - 2400000,
        'until': now + 1200000,
        'left': 1200000,
        'ranking': [
          {
            'name': 'DamarCraft',
            'marks': 4,
            'points': 71,
            'counts': [44, 7, 4],
          },
          {
            'name': 'Luna',
            'marks': 2,
            'points': 54,
            'counts': [25, 11, 2],
          },
          {
            'name': 'Naseem',
            'marks': 1,
            'points': 30,
            'counts': [8, 4, 3],
          },
        ],
      },
    'history': [
      for (final e
          in const [
            ('mill', 100),
            ('keep', 87),
            ('beacon', 100),
          ].asMap().entries)
        {
          'id': 7 - e.key,
          'kind': e.value.$1,
          'phase': e.value.$2 == 100 ? 'won' : 'ended',
          'at': now - (e.key + 1) * 86400000,
          'players': 6 + e.key,
          'percent': e.value.$2,
        },
    ],
  };
  final r = RallyRound.parse(b['round']);
  s.values.addAll({
    'profiles/u1': {'name': 'DAMAR'},
    'bankPulse': {...obj(s.values['bankPulse']), 'at': now, 'rally': b},
    'snapshot/at': now,
    'snapshot/rallyOps': {
      ...b,
      'log': [
        {'id': 8, 'text': 'بدء جولة', 'at': now - 2400000},
        {'id': 7, 'text': 'اكتمل الهدف', 'at': now - 5400000},
      ],
    },
    'reports': {
      't': {'id': true},
      'd': {'other': true},
    },
    'suggestions': {
      'a': {'state': 'pending', 'text': 'اقتراح تجريبي'},
      'b': {'state': 'pending'},
      'c': {'state': 'done'},
    },
    'jobs': {
      'a': {'state': 'running', 'at': now - 300000},
      'b': {'state': 'done', 'at': now - 100000},
    },
    'galleryReview': {
      'a': {'uid': 'u1', 'text': 'مراجعة'},
    },
    'activity': {
      for (final x
          in const [
            3,
            3,
            5,
            6,
            4,
            8,
            2,
            1,
            0,
            0,
            3,
            4,
            4,
            7,
            9,
            10,
            13,
            15,
            18,
            14,
            9,
            10,
            7,
            8,
          ].asMap().entries)
        'i${x.key}': {'at': now - (23 - x.key) * 3600000, 'count': x.value},
    },
    if (r != null)
      'community': {
        ...obj(s.values['community']),
        'x': {
          'uid': 'u2',
          'name': 'علي',
          'text': crewText(r, 0),
          'at': now - 200000,
        },
        'y': {
          'uid': 'u3',
          'name': 'نور',
          'text': crewText(r, 1),
          'at': now - 40000,
        },
      },
  });
  return s;
}

Future<void> press(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) {
    final parent =
        find.byType(Operations).evaluate().isNotEmpty
            ? find.byType(Operations)
            : find.byType(RallyPage);
    final scroll =
        find.descendant(of: parent, matching: find.byType(Scrollable)).first;
    if (scroll.evaluate().isNotEmpty) {
      t.state<ScrollableState>(scroll).position.jumpTo(0);
      await t.pumpAndSettle();
      if (f.evaluate().isEmpty) {
        await t.scrollUntilVisible(f, 180, scrollable: scroll, maxScrolls: 10);
      }
    }
  }
  if (f.hitTestable().evaluate().isEmpty) await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
  await t.pump(const Duration(milliseconds: 300));
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 10)),
  );
  await t.pumpAndSettle();
}

void rallyChecks() {
  test(
    'Team messages require a known route and round, age out, replace and withdraw by author',
    () {
      final r =
          RallyRound.parse(
            rallyFixture().values['snapshot/rallyOps']['round'],
          )!;
      expect(callNumber(crewText(r, 1)), 8);
      expect(callNumber('🚩 نداء #8'), null);
      expect(callNumber('${crewText(r, 2)}\nhttps://example.invalid'), null);
      final messages = {
        'a': {'uid': 'b', 'text': crewText(r, 1), 'at': 100},
        'b': {'uid': 'b', 'text': crewText(r, 2), 'at': 200},
      };
      expect(crewFrom(messages, r, 300).single.choice, 2);
      expect(crewFrom(messages, r, 1800200), isEmpty);
      messages['c'] = {'uid': 'b', 'text': crewText(r, -1), 'at': 210};
      expect(crewFrom(messages, r, 220), isEmpty);
      expect(
        RallyRound.parse({
          ...r.raw,
          'goals': [1, 0, 4],
        }),
        null,
      );
      expect(
        RallyRound.parse({
          ...r.raw,
          'counts': [0, 1, 21],
        }),
        null,
      );
      expect(RallyRound.parse({...r.raw, 'kind': 'other'}), null);
    },
  );
  test(
    'Attendance treats gaps as unknown, not zero. Latest high wins, shift copy omits sensitive content',
    () {
      final now = DateTime(2026, 12, 21, 21, 30);
      final n = now.millisecondsSinceEpoch;
      final hours = hoursOf({
        'a': {'at': n, 'count': 6},
        'b': {'at': n - 8500000, 'count': 6},
        'c': {'at': n - 1, 'count': 2},
        'd': {'at': n + 1, 'count': 15},
      }, now);
      expect(bestHour(hours), 23);
      expect(hours[22].peak, isNull);
      expect(hours.last.peak, 6);
      expect(nextDelay(hours.last.start, now), 1410);
      expect(bestHour(hoursOf({}, now)), -1);
      final shift = shiftText(
        {},
        {'secret': true},
        {
          'uid': {'text': 'secret', 'state': 'pending'},
        },
        {
          'id': {'text': 'private', 'state': 'pending', 'at': n - 121000},
        },
        now,
      );
      expect(shift, isNot(contains('secret')));
      expect(shift, isNot(contains('private')));
      expect(shift, contains('آخر 30  •  1'));
    },
  );
  test('Rally job type, revision, timestamp and revocation', () async {
    final s = rallyFixture(), stamp = DateTime.now().millisecondsSinceEpoch;
    final out = await worldRequest(
      s,
      {'op': 'pause', 'id': 8},
      18,
      stamp,
      rally: true,
    );
    expect(out['state'], 'done');
    final v = obj(s.values['jobs/zy']);
    expect(v['kind'], 'observerAction');
    expect(v['text'], startsWith('rally/1 '));
    expect(jsonDecode(str(v['text']).substring(8))['rev'], 18);
    s.values['roles/u1'] = 'member';
    await expectLater(
      worldRequest(s, {'op': 'cancel'}, 18, stamp, rally: true),
      throwsStateError,
    );
    expect(s.writes.length, 1);
  });
  for (final w in [320.0, 390.0]) {
    testWidgets(
      'Member opens team, role, poster and history without privileged reads • $w',
      (t) async {
        screen(t, w, 760);
        final s = rallyFixture();
        await t.pumpWidget(frame(shell(s), scale: w == 320 ? 1.17 : 1));
        await t.pumpAndSettle();
        await tab(t, 'النادي');
        await press(t, find.byKey(const ValueKey('rally-open')));
        expect(find.text('120 / 120'), findsOneWidget);
        await press(t, find.byTooltip('بطاقة الفريق'));
        expect(find.byType(PosterCanvas), findsOneWidget);
        await press(t, find.text('مربّع  1×1'));
        expect(t.getSize(find.byType(PosterCanvas)).height, 360);
        await press(t, find.byType(BackButton));
        await press(t, find.text('شلون أشارك؟'));
        expect(find.text('!team join'), findsOneWidget);
        Navigator.pop(t.element(find.text('!team join')));
        await t.pumpAndSettle();
        await press(t, find.text('الفريق'));
        await press(t, find.text('استخراج الخامات'));
        expect(find.text('نشر بالدردشة العامة؟'), findsOneWidget);
        expect(s.values.containsKey('community/new'), isFalse);
        await press(t, find.text('تأكيد'));
        expect(callNumber(s.values['community/new']['text']), 8);
        await press(t, find.text('السجل'));
        expect(find.text('سجل الفريق'), findsOneWidget);
        expect(
          s.reads.keys.any(
            (e) => e.startsWith('snapshot') || e == 'reports' || e == 'jobs',
          ),
          false,
        );
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'A chat call opens the current challenge. No posting interface if chat disabled',
    (t) async {
      screen(t, 390);
      final s = rallyFixture();
      await t.pumpWidget(frame(shell(s)));
      await t.pumpAndSettle();
      await press(t, find.text('افتح ساحة الفريق').first);
      expect(find.text('أهداف الجولة'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        frame(
          Scaffold(
            body: RallyPage(
              s,
              config: FakeConfig()..community = false,
              fromRound: 5,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await press(t, find.text('الفريق'));
      expect(find.text('نسّق دورك'), findsNothing);
      expect(find.textContaining('نداء الجولة 5 قديم'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Admin can preview, cancel then confirm a scheduled preset; snapshot goes only via job',
    (t) async {
      screen(t, 360, 840);
      final s = rallyFixture(blank: true);
      await t.pumpWidget(frame(Scaffold(body: RallyConsole(s))));
      await t.pumpAndSettle();
      await press(t, find.text('حصن الفجر'));
      await press(t, find.text('خفيف'));
      await press(t, find.text('بعد 15 د'));
      await press(t, find.text('مراجعة الجولة'));
      await press(t, find.text('إلغاء'));
      expect(s.writes, isEmpty);
      await press(t, find.text('مراجعة الجولة'));
      await press(t, find.text('تأكيد'));
      expect(s.writes, ['jobs/zy']);
      final data = jsonDecode(
        str(obj(s.values['jobs/zy'])['text']).substring(8),
      );
      expect(data['goals'], [80, 12, 6]);
      expect(data['delay'], 15);
      expect(data['kind'], 'keep');
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Operations, time selection, report preview and paused controls at narrow width',
    (t) async {
      screen(t, 320, 740);
      final s = rallyFixture(phase: 'paused');
      await t.pumpWidget(frame(shell(s, admin: true)));
      await t.pumpAndSettle();
      await press(t, find.byTooltip('لوحة الإدارة'));
      await press(t, find.text('غرفة الإدارة'));
      expect(find.byType(Attendance), findsOneWidget);
      await press(t, find.text('ملخص المناوبة'));
      expect(find.text('نسخ الملخص'), findsOneWidget);
      await press(t, find.text('رجوع'));
      await press(t, find.text('إدارة الجولة'));
      expect(find.text('استئناف'), findsOneWidget);
      await press(t, find.text('استئناف'));
      await press(t, find.text('إلغاء'));
      expect(s.writes.where((e) => e.startsWith('jobs')), isEmpty);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  for (final hasRound in [true, false]) {
    testWidgets(
      'Plan directly from the attendance chart, existing round = $hasRound',
      (t) async {
        screen(t, 390, 832);
        final s = rallyFixture(blank: !hasRound);
        await t.pumpWidget(frame(Scaffold(body: Operations(s))));
        await t.pumpAndSettle();
        await press(t, find.textContaining('تجهيز جولة للساعة'));
        expect(find.byType(RallyConsole), findsOneWidget);
        expect(
          t.widget<RallyConsole>(find.byType(RallyConsole)).delay,
          inInclusiveRange(1, 1440),
        );
        if (hasRound) {
          expect(find.textContaining('ما حجزنا الموعد'), findsOneWidget);
          expect(find.text('جولة جديدة'), findsNothing);
        } else {
          expect(find.text('جولة جديدة'), findsOneWidget);
        }
        expect(s.writes, isEmpty);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'Won round, older bridge, and stale clocks never enable game controls',
    (t) async {
      screen(t, 320, 750);
      final s = rallyFixture(phase: 'won');
      await t.pumpWidget(frame(Scaffold(body: RallyPage(s))));
      await t.pumpAndSettle();
      expect(find.text('شلون أشارك؟'), findsNothing);
      final old = worldFixture();
      await t.pumpWidget(frame(Scaffold(body: RallyPage(old))));
      await t.pumpAndSettle();
      expect(find.textContaining('تحتاج تحديث الجسر'), findsOneWidget);
      s.values['snapshot/at'] = 1;
      await t.pumpWidget(frame(Scaffold(body: RallyConsole(s))));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('مراجعة الجولة'));
      expect(
        t
            .widget<FilledButton>(
              find.ancestor(
                of: find.text('مراجعة الجولة'),
                matching: find.byWidgetPredicate((x) => x is FilledButton),
              ),
            )
            .onPressed,
        isNull,
      );
      await t.pumpWidget(const SizedBox());
    },
  );
}
