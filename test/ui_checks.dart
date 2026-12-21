import 'package:damarccrr/atlas.dart';
import 'package:damarccrr/admin.dart';
import 'package:damarccrr/observer.dart';
import 'dart:async';
import 'package:damarccrr/chat.dart';
import 'package:damarccrr/data.dart';
import 'package:damarccrr/design.dart';
import 'package:damarccrr/main.dart' as app;
import 'package:damarccrr/navigation.dart';
import 'package:damarccrr/ork.dart';
import 'package:damarccrr/item_textures.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

// In-memory test double. No network, Firebase initialization or credentials.
class FakeConfig extends Fake implements LiveConfig {
  @override
  bool community = true;
  @override
  bool maintenance = false;
  @override
  String announcement = '';
  @override
  String status = 'جاهز';
}

class _User extends Fake implements User {
  @override
  String get uid => 'u1';
}

class _Auth extends Fake implements FirebaseAuth {
  @override
  User get currentUser => _User();
}

class Snap extends Fake implements DataSnapshot {
  @override
  final String? key;
  @override
  final Object? value;
  Snap(this.key, this.value);
  @override
  bool get exists => value != null;
  @override
  Iterable<DataSnapshot> get children =>
      obj(value).entries.map((e) => Snap(e.key, e.value));
}

class Event extends Fake implements DatabaseEvent {
  @override
  final DataSnapshot snapshot;
  @override
  final DatabaseEventType type;
  Event(this.snapshot, [this.type = DatabaseEventType.value]);
}

class FakeStore extends Fake implements Store {
  final values = <String, dynamic>{};
  final reads = <String, int>{};
  final writes = <String>[];
  Completer<void>? delay;
  @override
  String get uid => 'u1';
  @override
  final auth = _Auth();
  @override
  Stream<DatabaseEvent> get connection =>
      Stream.value(Event(Snap('connected', true)));
  @override
  DatabaseReference ref(String path) => TestRef(this, path);
  FakeStore() {
    final now = DateTime.now().millisecondsSinceEpoch;
    values.addAll({
      'roles/u1': 'admin',
      'playerNames/u1': 'DamarCraft',
      'cards/u1': {'bio': 'أبني مدن صغيرة وأحب استكشاف الكهوف.'},
      'badges/u1': {
        'a': {'title': 'المؤسس'},
        'b': {'title': 'بنّاء الموسم'},
      },
      'community': {
        for (final e
            in [
              ('a', 'u2', 'علي', 'منو موجود بالسيرفر اليوم؟'),
              ('b', 'u1', 'DAMAR', 'آني موجود، دا أكمل جسر القرية.'),
              ('c', 'u2', 'علي', 'أجيب وياي خشب لو حجر؟'),
              ('d', 'u3', 'نور', 'الخشب موجود عندي، نحتاج حجر.'),
              ('e', 'u1', 'DAMAR', 'تمام، نلتقي يم بوابة السوق.'),
            ].asMap().entries)
          e.value.$1: {
            'uid': e.value.$2,
            'name': e.value.$3,
            'text': e.value.$4,
            'at': now - (4 - e.key) * 60000,
            if (e.key == 3) 'replyId': 'c',
          },
      },
      'gameChat': {
        'z': {'name': 'Builder', 'text': 'Ready', 'at': now},
      },
      'bankPulse': {'at': now, 'version': 4, 'online': 8},
      'ork/accounts/u1': {
        'balance': 2450,
        'holds': {
          'h': {'price': 250, 'item': 'glass', 'count': 12},
        },
        'mail': {'diamond': 14, 'glass': 69},
        'vault': {'stone': 12},
        'box': 'Overworld',
      },
      'ork/shops': {
        'u2': {'name': 'متجر القرية'},
      },
      'ork/market': {
        'v': {
          'owner': 'u2',
          'name': 'علي',
          'item': 'diamond_sword',
          'count': 1,
          'price': 150,
        },
        'u': {
          'owner': 'u2',
          'name': 'علي',
          'item': 'ender_pearl',
          'count': 8,
          'price': 50,
        },
        'w': {
          'owner': 'u2',
          'name': 'علي',
          'item': 'glass',
          'ends': now + 360000,
          'count': 16,
          'price': 10,
          'bids': 1,
        },
      },
      'winners': {'a': 'u1'},
      'gallery': {
        's': {'uid': 'u1'},
      },
      'playerStats/u1': {
        'level': 7,
        'joins': 4,
        'kills': 11,
        'seconds': 4000,
        'deaths': 0,
        'at': now,
      },
      'snapshot': {
        'at': now,
        'players': [
          {'name': 'DamarCraft'},
        ],
      },
    });
  }
}

class TestRef extends Fake implements DatabaseReference {
  final FakeStore s;
  Object? filterUid;
  @override
  final String path;
  TestRef(this.s, this.path);
  @override
  String get key => path.split('/').last;
  @override
  Stream<DatabaseEvent> get onValue {
    s.reads.update(path, (n) => n + 1, ifAbsent: () => 1);
    final value = s.values[path];
    final result =
        filterUid == null
            ? value
            : (obj(value)..removeWhere((k, v) => obj(v)['uid'] != filterUid));
    return Stream.value(Event(Snap(key, result)));
  }

  @override
  Stream<DatabaseEvent> get onChildAdded => Stream.fromIterable(
    obj(s.values[path]).entries.map(
      (e) => Event(Snap(e.key, e.value), DatabaseEventType.childAdded),
    ),
  );
  @override
  Stream<DatabaseEvent> get onChildRemoved => const Stream.empty();
  @override
  Stream<DatabaseEvent> get onChildChanged => const Stream.empty();
  @override
  Future<DataSnapshot> get() async => Snap(key, s.values[path]);
  @override
  Future<DatabaseEvent> once([
    DatabaseEventType eventType = DatabaseEventType.value,
  ]) async => Event(await get());
  @override
  DatabaseReference push() => TestRef(s, '$path/zy');
  @override
  Query orderByKey() => this;
  @override
  Query orderByChild(String path) => this;
  @override
  Query equalTo(Object? value, {String? key}) {
    filterUid = value;
    return this;
  }

  @override
  Query limitToLast(int limit) => this;
  @override
  Future<void> set(Object? value) async {
    s.writes.add(path);
    if (path.startsWith('community/') && s.delay != null) await s.delay!.future;
    s.values[path] = value;
  }
}

Widget frame(Widget home, {double scale = 1}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: design(crimson),
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  builder:
      (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
  home: home,
);
Widget shell(FakeStore store, {bool admin = false}) =>
    app.Shell(store: store, name: 'DAMAR', admin: admin, config: FakeConfig());
void screen(WidgetTester t, double w, [double h = 780]) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(w, h);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

Future<void> tab(WidgetTester t, String label) async {
  await t.tap(
    find.descendant(of: find.byType(DamarBar), matching: find.text(label)),
  );
  await t.pumpAndSettle();
}

void uiChecks() {
  test('Arabic search, namespace, owner, auction and stable price order', () {
    expect(normalize('  الأَعْضَاء '), normalize('الاعضاء'));
    final s = FakeStore();
    final index = ListingIndex(obj(s.values['ork/market']), {});
    expect(
      index.select(auction: false, sort: ListingOrder.cheapest).first.key,
      'u',
    );
    expect(
      index.select(auction: false, sort: ListingOrder.highest).first.key,
      'v',
    );
    expect(index.select(auction: true).single.key, 'w');
    expect(index.select(auction: false, owner: 'u1'), isEmpty);
    expect(
      index.select(auction: false, filter: 'diamond sword').single.key,
      'v',
    );
    expect(
      ListingIndex({
        'a': {'item': 'thing:wood_plank'},
      }, {}).select(auction: false, filter: 'wood_plank').single.key,
      'a',
    );
  });

  testWidgets(
    'Immediate draft, no double send, failed message retry keeps same ID',
    (t) async {
      screen(t, 340);
      final s = FakeStore()..delay = Completer<void>();
      await t.pumpWidget(
        frame(
          Scaffold(
            body: ChatPage(
              store: s,
              name: 'DAMAR',
              admin: false,
              enabled: true,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'رسالة متأخرة');
      await t.pump();
      await t.tap(find.byTooltip('إرسال'));
      await t.pump();
      expect(find.text('رسالة متأخرة'), findsOneWidget);
      expect(find.byIcon(Icons.schedule), findsOneWidget);
      expect(s.writes, ['community/zy']);
      s.delay!.completeError(Exception('offline'));
      await t.pumpAndSettle();
      expect(find.text('إعادة الإرسال'), findsOneWidget);
      s.delay = null;
      await t.tap(find.text('إعادة الإرسال'));
      await t.pumpAndSettle();
      expect(s.writes, ['community/zy', 'community/zy']);
      expect(find.text('إعادة الإرسال'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  for (final width in [320.0, 390.0]) {
    testWidgets(
      'Member tabs, shared avatars, drafts, search, read-only, keyboard $width',
      (t) async {
        screen(t, width);
        final s = FakeStore();
        await t.pumpWidget(frame(shell(s), scale: width == 320 ? 1.15 : 1));
        await t.pumpAndSettle();
        expect(find.byTooltip('لوحة الإدارة'), findsNothing);
        expect(s.reads['avatars/u2'], 1);
        expect(s.reads['ork/market'], isNull);
        await t.enterText(find.byType(TextField), 'مسودة خاصة');
        t.view.viewInsets = const FakeViewPadding(bottom: 330);
        addTearDown(t.view.resetViewInsets);
        await t.pumpAndSettle();
        expect(find.byType(DamarBar), findsNothing);
        expect(find.text('مسودة خاصة'), findsOneWidget);
        t.view.resetViewInsets();
        await t.pumpAndSettle();
        await t.tap(find.text('اللعبة'));
        await t.pumpAndSettle();
        expect(find.byType(Composer), findsNothing);
        expect(find.text('Ready'), findsOneWidget);
        await t.tap(find.text('العامة'));
        await t.pumpAndSettle();
        expect(find.text('مسودة خاصة'), findsOneWidget);
        await t.tap(find.byTooltip('بحث في المحادثة'));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField), 'القرية');
        await t.pumpAndSettle();
        expect(find.byType(ChatBubble), findsOneWidget);
        await t.tap(find.byTooltip('إغلاق البحث'));
        await t.pumpAndSettle();
        await tab(t, 'النادي');
        expect(find.text('المعرض'), findsOneWidget);
        await tab(t, 'السوق');
        expect(find.text('22.00 ORK'), findsOneWidget);
        await t.tap(find.byTooltip('إخفاء الرصيد'));
        await t.pumpAndSettle();
        expect(find.text('22.00 ORK'), findsNothing);
        await t.ensureVisible(find.text('بريدي'));
        await t.pumpAndSettle();
        await t.tap(find.text('بريدي'));
        await t.pumpAndSettle();
        expect(find.text('الصندوق الأزرق مرتبط'), findsOneWidget);
        await tab(t, 'حسابي');
        expect(find.text('تعديل الملف'), findsOneWidget);
        await tab(t, 'الدردشة');
        expect(find.text('مسودة خاصة'), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'Lazy market creates visible rows, keeps query stable while filtering',
    (t) async {
      screen(t, 360);
      final s = FakeStore();
      s.values['ork/market'] = {
        for (int i = 0; i < 500; i++)
          'p$i': {
            'item': 'apple',
            'price': 123,
            'count': 24,
            'name': 'عضو $i',
            'owner': 'u2',
          },
      };
      await t.pumpWidget(frame(Scaffold(body: MarketPage(s))));
      await t.pumpAndSettle();
      final count = find.byType(ItemTextureImage).evaluate().length;
      debugPrint('mounted rows at 360x780: $count');
      expect(count, inInclusiveRange(1, 12));
      await t.enterText(find.byType(TextField), 'عضو 499');
      await t.pumpAndSettle();
      expect(find.byType(ItemTextureImage), findsOneWidget);
      expect(s.reads['ork/market'], 1);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Admin drawer, role guard and club launcher', (t) async {
    screen(t, 360);
    final s = FakeStore();
    await t.pumpWidget(frame(shell(s, admin: true)));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('لوحة الإدارة'));
    await t.pumpAndSettle();
    expect(find.text('إدارة السيرفر'), findsOneWidget);
    await t.tap(find.text('نظرة عامة'));
    await t.pumpAndSettle();
    expect(find.text('اللاعبون في آخر لقطة'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('اختصارات وبحث'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'الاعضاء');
    await t.pumpAndSettle();
    expect(find.text('دليل الأعضاء'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Role recheck blocks the route after admin revocation', (
    t,
  ) async {
    screen(t, 340);
    final s = FakeStore()..values['roles/u1'] = 'member';
    await t.pumpWidget(frame(shell(s, admin: true)));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('لوحة الإدارة'));
    await t.pumpAndSettle();
    await t.tap(find.text('نظرة عامة'));
    await t.pumpAndSettle();
    expect(find.text('الصلاحية غير متاحة'), findsOneWidget);
    expect(s.reads['snapshot'], isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Map zoom can reset and the public page has no private queries', (
    t,
  ) async {
    screen(t, 360);
    final s = FakeStore();
    s.values['landmarks'] = {
      'hub': {'title': 'القرية', 'dim': 'overworld', 'x': 0, 'z': 0},
    };
    s.values['terrain/hub'] = {
      'dim': 'overworld',
      'x': 0,
      'z': 0,
      'side': 9,
      'step': 1,
      'colors': 'g' * 81,
      'relief': '2' * 81,
    };
    await t.pumpWidget(frame(Scaffold(body: Atlas(s))));
    await t.pumpAndSettle();
    final viewer = t.widget<InteractiveViewer>(find.byType(InteractiveViewer));
    viewer.transformationController!.value = Matrix4.diagonal3Values(2, 2, 1);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('إرجاع الخريطة لحجمها الأصلي'));
    await t.pumpAndSettle();
    expect(viewer.transformationController!.value, Matrix4.identity());
    expect(s.reads.keys.where((v) => v.startsWith('atlasPrivate/')), isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Inventory shows actual slots and a missing texture fallback on a compact screen',
    (t) async {
      screen(t, 320, 700);
      final s = FakeStore();
      s.values['observer/details/a'] = {
        'inventoryAvailable': true,
        'dimension': 'minecraft:overworld',
        'mode': 'survival',
        'inventory': {
          'size': 36,
          'selected': 0,
          'slots': {
            's0': {'id': 'minecraft:diamond_sword', 'amount': 1},
            's1': {'id': 'custom:rare_box', 'amount': 5},
          },
        },
      };
      await t.pumpWidget(
        frame(ObserverProfile(store: s, id: 'a', name: 'DamarCraft')),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('المخزون'));
      await t.pumpAndSettle();
      expect(find.text('الخانات السريعة'), findsOneWidget);
      expect(find.byType(ItemTextureImage), findsNWidgets(2));
      expect(find.byTooltip('لا توجد صورة مطابقة لهذا العنصر'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Member filter reuses both admin streams and avoids eagerly reading every avatar',
    (t) async {
      screen(t, 360);
      final s = FakeStore();
      s.values['profiles'] = {
        for (int i = 0; i < 250; i++) 'a$i': {'name': 'لاعب $i'},
      };
      await t.pumpWidget(frame(Scaffold(body: MembersPage(store: s))));
      await t.pumpAndSettle();
      expect(
        s.reads.keys.where((v) => v.startsWith('avatars/')).length,
        lessThan(30),
      );
      await t.enterText(find.byType(TextField), 'لاعب 233');
      await t.pumpAndSettle();
      expect(find.text('لاعب 233'), findsWidgets);
      expect(s.reads['profiles'], 1);
      expect(s.reads['roles'], 1);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Market sections preserve auction, inventory and receipt flows', (
    t,
  ) async {
    screen(t, 360, 740);
    final s = FakeStore();
    await t.pumpWidget(frame(Scaffold(body: MarketPage(s))));
    await t.pumpAndSettle();
    for (final e in [
      ('المزاد', 'زايد'),
      ('مستودعي', 'إنشاء مزاد'),
      ('السجل', 'المشتريات • 0'),
      ('المتاجر', 'شراء'),
    ]) {
      await t.ensureVisible(find.text(e.$1));
      await t.pumpAndSettle();
      await t.tap(find.text(e.$1));
      await t.pumpAndSettle();
      expect(find.text(e.$2), findsWidgets);
      expect(t.takeException(), isNull);
    }
    expect(s.writes, isEmpty);
  });
}
