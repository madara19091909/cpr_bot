import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'design.dart';
import 'rally_model.dart';

// Four construction milestones. The artwork never touches blocks in the world.
class RallyArt extends StatelessWidget {
  final String kind;
  final int percent;
  final Widget child;
  const RallyArt(
    this.kind, {
    required this.child,
    this.percent = 100,
    super.key,
  });
  @override
  Widget build(BuildContext c) {
    final level =
        percent >= 100
            ? 3
            : percent >= 66
            ? 2
            : percent >= 33
            ? 1
            : 0;
    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: RallyScene(kind, level)),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0x00100e19),
                    Color(0x00100e19),
                    Color(0xa80e0e17),
                    Color(0xfb101016),
                  ],
                  stops: [0, .32, .59, .97],
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x00100d16),
                    Color(0x04100d16),
                    Color(0xb8101016),
                  ],
                  stops: [0, .66, 1],
                ),
              ),
            ),
          ),
          child,
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.fromBorderSide(
                    BorderSide(color: Color(0x29fee1cc)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RallyScene extends CustomPainter {
  final String kind;
  final int level;
  RallyScene(this.kind, this.level);
  @override
  bool shouldRepaint(RallyScene old) => kind != old.kind || level != old.level;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final fort = kind == 'keep', mill = kind == 'mill';
    final rng = math.Random(
      fort
          ? 54
          : mill
          ? 7
          : 12,
    );
    final pen = Paint()..isAntiAlias = false;
    void box(num x, num y, num w, num h, int color) {
      canvas.drawRect(
        Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()),
        pen..color = Color(color),
      );
    }

    void light(double x, double y, double r, int color) {
      final area = Rect.fromCircle(center: Offset(x, y), radius: r);
      canvas.drawRect(
        area,
        Paint()
          ..shader = RadialGradient(
            colors: [Color(color), Color(color & 0xffffff)],
          ).createShader(area),
      );
    }

    canvas.save();
    const width = 196.0;
    final h = (size.height / size.width * width).clamp(76.0, 108.0);
    canvas.scale(size.width / width, size.height / h);
    final horizon = h * .72;
    final sky = Rect.fromLTWH(0, 0, width, h);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, .37, .64, .76, 1],
          colors:
              (fort
                      ? [
                        0xff100e20,
                        0xff50233f,
                        0xffec5b57,
                        0xff69374a,
                        0xff161527,
                      ]
                      : mill
                      ? [
                        0xff2e1a2a,
                        0xffa54347,
                        0xffffb16f,
                        0xffa74d42,
                        0xff251b23,
                      ]
                      : [
                        0xff17172f,
                        0xff743048,
                        0xffff7968,
                        0xff823744,
                        0xff181628,
                      ])
                  .map(Color.new)
                  .toList(),
        ).createShader(sky),
    );
    light(40, h * .48, 50, 0x99ff9070);
    for (int i = 0; i < 70; i++) {
      box(
        rng.nextInt(146),
        rng.nextInt(34),
        .6,
        .6,
        i.isOdd ? 0xbafff8df : 0x7effb189,
      );
    }
    final sunX =
            fort
                ? 59
                : mill
                ? 27
                : 31,
        sunY = (h * .419).round();
    light(sunX.toDouble(), sunY.toDouble(), 24, 0xaaffaa6a);
    for (int i = -11; i <= 11; i++) {
      final a = math.sqrt(126 - i * i).round();
      box(sunX - a, sunY + i, a * 2, 1, i < 4 ? 0xffffebbe : 0xffffc488);
    }
    for (int i = 0; i < 21; i++) {
      final x = rng.nextInt(124),
          y = 7 + rng.nextInt(38),
          w = rng.nextInt(20) + 9;
      box(x, y, w, 1, 0x50ffb596);
      box(x + 4, y - 1, w ~/ 2, 1, 0x30ffa280);
    }
    for (int i = 0; i < 3; i++) {
      final x = mill ? 63 + i * 5 : 12 + i * 5, y = 17 + (i == 1 ? 2 : 0);
      box(x, y, 1, 1, 0xff332132);
      box(x + 1, y + 1, 2, 1, 0xff332132);
      box(x + 3, y, 1, 1, 0xff332132);
    }
    for (int j = 0; j < 3; j++) {
      final color = [0x796a3146, 0xc73e2139, 0xff281d32][j];
      for (int i = 0; i < 140; i += 2) {
        final a =
            (math.sin(i / 9 + j * 2) + math.cos(i / 13) + 2) * 3 +
            rng.nextInt(3);
        final y = horizon - ((15 - j * 6) + a).round();
        box(i, y, 2, horizon - y + 1, color);
        if (j == 2 && rng.nextInt(3) == 0) {
          box(i, y - 2, 2, 3, color);
          box(i + .5, y - 4, 1, 2, color);
        }
      }
    }
    box(0, horizon, 132, h - horizon, 0x71331a32);
    for (int i = 0; i < 110; i++) {
      final high = i % 3 == 1;
      box(
        high ? sunX + rng.nextInt(20) - 12 : rng.nextInt(118),
        horizon + rng.nextInt((h - horizon).floor()),
        rng.nextInt(11) + 1,
        1,
        high ? 0x9affa380 : 0x6b9b4356,
      );
    }
    canvas.translate(0, horizon - 66);
    // Rock shelf, spruce silhouettes and lanterns.
    const dark = 0xff191522,
        shade = 0xff3b2330,
        edge = 0xffab5240,
        lit = 0xffffda91;
    void pine(int x, int y, int s) {
      box(x - 1, y - s, 2, s, dark);
      for (int j = 0; j < 4; j++) {
        final w = (j + 1) * .095 * s;
        box(x - w, y - s + j * s * .18, 2 * w, s * .22, dark);
        box(x - w, y - s + j * s * .18, w * .8, 1, 0xff6a3642);
      }
    }

    for (int i = 0; i < 23; i++) {
      final x = i * 4;
      final top = 59 + ((x - 44) * (x - 44) / 137).round() + rng.nextInt(3);
      box(x, top, 4, 72 - top + rng.nextInt(4), dark);
      box(x, top, 4, 1, mill ? 0xffd16e3f : 0xff974445);
      box(x, top + 1, 3, rng.nextInt(4) + 1, shade);
      box(x + 1, top + 4, 1, 2, 0xff4f263c);
    }
    pine(17, 65, 17);
    pine(25, 63, 12);
    pine(74, 65, 20);
    pine(81, 68, 15);
    void flag(int x, int y) {
      box(x, y, 1, 12, dark);
      box(x + 1, y, 8, 5, 0xfffa4d56);
      box(x + 7, y + 1, 5, 4, 0xffb72b46);
      box(x + 1, y, 6, 1, 0xffff9977);
      box(x + 11, y + 4, 2, 2, 0xffc53845);
    }

    void lamp(num x, num y) {
      box(x - 1, y - 1, 4, 6, dark);
      box(x, y, 2, 3, lit);
      light(x.toDouble() + 1, y.toDouble() + 1, 7, 0x96ff8940);
    }

    // The scene rises with the combined percentage, including partial goals.
    if (!fort && !mill) {
      final cut = [42, 31, 17, 8][level];
      for (int i = 0; i < 5; i++) {
        final y = 20 + 8 * i, w = 7 + i;
        if (y + 8 <= cut) continue;
        final ink = i.isEven ? 0xfff3c59f : 0xffeb4550;
        box(45 - w, y, 2 * w, 8, dark);
        box(46 - w, y, w, 8, ink);
        box(46, y, w - 2, 8, i.isEven ? 0xff9e5653 : 0xff7e2539);
        box(46 - w, y, 2, 8, i.isEven ? 0xffffe2b8 : 0xffff765e);
        box(42, y + 1, 2, 4, dark);
        box(42, y + 2, 1, 2, lit);
        box(45 + w - 4, y + 5, 3, 1, shade);
      }
      box(32, 58, 26, 3, dark);
      box(33, 57, 23, 1, edge);
      box(43, 53, 5, 7, dark);
      box(44, 54, 3, 6, shade);
      if (level >= 2) {
        box(34, 19, 22, 3, dark);
        box(35, 19, 20, 1, lit);
        box(37, 11, 16, 8, shade);
        box(39, 12, 12, 6, 0xfff88551);
        box(40, 12, 2, 7, dark);
        box(48, 12, 2, 7, dark);
      }
      if (level == 3) {
        for (int i = 0; i < 5; i++) {
          box(34 + i * 2, 11 - i * 2, 22 - i * 4, 2, dark);
          box(34 + i * 2, 11 - i * 2, 7 - i, 1, 0xfffd6046);
        }
        box(44, 0, 2, 5, dark);
        for (int i = 1; i < 40; i++) {
          box(44 - i, 15 - i ~/ 6, 1, 1 + 2 * (i ~/ 6), 0x50ffe6a4);
        }
        light(45, 15, 21, 0xeaffbb61);
        box(43, 13, 4, 4, 0xfffff5ce);
      }
      box(54, 53, 12, 8, shade);
      box(55, 55, 6, 6, edge);
      lamp(57, 56);
      box(52, 52, 16, 2, dark);
      box(55, 50, 10, 2, dark);
    } else if (fort) {
      void tower(int x, int depth) {
        final y = depth;
        box(x, y, 14, 61 - y, dark);
        box(x + 1, y, 7, 60 - y, 0xff874247);
        box(x + 2, y, 2, 60 - y, edge);
        for (var j = y + 5; j < 57; j += 9) {
          box(x + 3, j, 3, 5, dark);
          box(x + 4, j + 1, 1, 3, lit);
          box(x + 9, j + 4, 3, 1, shade);
        }
        box(x - 1, y - 2, 16, 4, dark);
        box(x - 1, y + 1, 14, 1, edge);
        for (int j = 0; j < 4; j++) {
          box(x - 1 + j * 4, y - 5, 3, 4, dark);
          box(x - 1 + j * 4, y - 5, 2, 1, 0xffdd7457);
        }
      }

      tower(36, [45, 34, 23, 18][level]);
      tower(24, [53, 47, 37, 30][level]);
      tower(52, [54, 45, 34, 25][level]);
      if (level == 3) flag(42, 3);
      box(28, 45, 35, 16, shade);
      box(28, 44, 35, 2, dark);
      box(28, 44, 33, 1, edge);
      box(41, 50, 9, 11, dark);
      box(43, 48, 5, 4, dark);
      lamp(35, 51);
      lamp(54, 51);
    } else {
      final y = [41, 32, 25, 24][level];
      box(34, y, 23, 60 - y, 0xffe29462);
      box(48, y, 11, 60 - y, 0xff793945);
      for (var j = 0; j < 3; j++) {
        box(34, y + 8 * j, 25, 2, shade);
      }
      for (int i = 0; i < 8; i++) {
        box(29 + i * 2, y - i * 2, 34 - i * 4, 2, 0xffa32e3c);
        box(29 + i * 2, y - i * 2, 15 - i * 2, 1, 0xffff9760);
      }
      box(40, 51, 7, 9, shade);
      lamp(50, 50);
      if (level >= 1) {
        for (int i = 0; i < (level == 1 ? 2 : 4); i++) {
          canvas.save();
          canvas.translate(45, y + 5);
          canvas.rotate(math.pi * (i * .5 + .15));
          box(0, -1, level == 3 ? 23 : 16, 2, shade);
          if (level == 3) {
            box(7, -6, 15, 5, 0xffffd691);
            for (int k = 0; k < 4; k++) {
              box(7 + 4 * k, -6, 1, 5, shade);
            }
          }
          canvas.restore();
        }
        box(43, y + 3, 5, 5, dark);
        box(44, y + 4, 3, 3, lit);
      }
      for (int x = 12; x < 74; x += 2) {
        final y = 65 + rng.nextInt(4);
        box(x, y - 6, 1, 6, edge);
        box(x, y - 7, 1, 4, lit);
      }
    }
    lamp(27, 60);
    lamp(70, 60);
    pine(0, 87, 32);
    pine(8, 90, 22);
    canvas.restore();
  }
}

class RallyHero extends StatelessWidget {
  final RallyRound round;
  final bool fresh, small;
  const RallyHero(
    this.round, {
    super.key,
    this.fresh = true,
    this.small = false,
  });
  @override
  Widget build(BuildContext c) {
    final time = round.timing(DateTime.now().millisecondsSinceEpoch);
    return RallyArt(
      round.kind,
      percent: round.percent,
      child: Padding(
        padding: EdgeInsets.all(small ? 14 : 17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FractionallySizedBox(
              widthFactor: .58,
              alignment: Alignment.centerRight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'تحدّي الفريق   /   ${round.id}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xffffb0ac),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    round.plan.name,
                    style: TextStyle(
                      fontSize: small ? 20 : 24,
                      fontWeight: FontWeight.bold,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${round.people} مشارك  •  ${fresh ? time : 'آخر لقطة'}',
                    style: const TextStyle(
                      color: white,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: small ? 14 : 34),
            Row(
              children: [
                Text(
                  '${round.percent}%',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    color: white,
                    fontFamily: 'DamarLatin',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: LinearProgressIndicator(
                    borderRadius: BorderRadius.circular(9),
                    minHeight: 6,
                    value: round.percent / 100,
                    color: crimson,
                    backgroundColor: const Color(0x55d8b4ba),
                  ),
                ),
                if (small) ...[
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    textDirection: TextDirection.ltr,
                    size: 16,
                    color: white,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
