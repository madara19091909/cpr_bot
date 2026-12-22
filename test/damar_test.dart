import 'rally_checks.dart';
import 'world_checks.dart';
import 'ui_checks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:damarccrr/design.dart';
import 'package:damarccrr/kit.dart';
import 'package:damarccrr/ork.dart';
import 'package:damarccrr/member.dart';

void main() {
  uiChecks();
  worldChecks();
  rallyChecks();
  test('ORK integer scale, Arabic numerals, no floating point rounding', () {
    expect(amount('١٢٫٣٤'), 1234);
    expect(amount('1.1'), 110);
    expect(amount('٣'), 300);
    for (final x in [
      '1.000',
      '0.009',
      '1e3',
      '-0.3',
      '1.',
      '.1',
      'Infinity',
      '10000000000',
    ]) {
      expect(amount(x), 0);
    }
    expect(ork(-1), '-0.01 ORK');
  });
  const account = {
    'balance': 320,
    'holds': {
      'R1': {'price': 85, 'item': 'glass', 'count': 64},
    },
    'mail': {'stone': 64 * 52, 'glass': 1},
  };
  test('held items reserve inbox capacity', () {
    expect(holds(account), 85);
    expect(slots(account), 54);
  });
  testWidgets('profile scroll offset and club expansion do not collide', (
    t,
  ) async {
    final bucket = PageStorageBucket();
    final anchor = GlobalKey();
    const profileKey = PageStorageKey<String>('member/damar');

    Future<void> mount(bool showTile) async {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PageStorage(
              bucket: bucket,
              child: KeyedSubtree(
                key: profileKey,
                child: Builder(
                  key: anchor,
                  builder:
                      (context) =>
                          showTile
                              ? const ClubParticipationTile(
                                uid: 'damar',
                                children: [Text('club details')],
                              )
                              : const SizedBox(),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await mount(false);
    bucket.writeState(anchor.currentContext!, 120.0);
    await mount(true);
    expect(t.takeException(), isNull);
    expect(find.text('المشاركة في النادي'), findsOneWidget);
    await t.tap(find.text('المشاركة في النادي'));
    await t.pumpAndSettle();
    expect(find.text('club details'), findsOneWidget);
    expect(bucket.readState(anchor.currentContext!), 120.0);

    await mount(false);
    await mount(true);
    expect(t.takeException(), isNull);
    expect(find.text('club details'), findsOneWidget);
    expect(bucket.readState(anchor.currentContext!), 120.0);
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('RTL member profile and wallet • $width', (t) async {
      t.view.physicalSize = Size(width, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          theme: design(crimson),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: inset,
              child: Column(
                children: [
                  MemberCover(
                    name: 'اسم عضو طويل لاختبار العرض على الشاشات الصغيرة',
                    player: 'PlayerWithLongName',
                    bio: 'أهلاً وسهلاً',
                    avatar: const CircleAvatar(radius: 39),
                    cover: const ColoredBox(color: panel),
                    onEdit: () {},
                  ),
                  gap,
                  WalletCard(account, onSend: () {}),
                  gap,
                  const GameRecord({
                    'worlds': {'nether': 1234},
                    'level': 23,
                    'xp': 192,
                    'deaths': 0,
                    'distance': 780,
                    'placed': 310,
                    'broken': 3000,
                    'joins': 1,
                    'kills': 1,
                    'seconds': 3456,
                  }),
                ],
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('2.35 ORK'), findsOneWidget);
      expect(find.text('جواز السفر'), findsOneWidget);
    });
  }
}
