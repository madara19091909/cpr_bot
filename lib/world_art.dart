import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'design.dart';

const worldIds = ['overworld', 'nether', 'the_end'];
const worldNames = {
  'overworld': 'العالم الرئيسي',
  'nether': 'النذر',
  'the_end': 'الإند',
};
const worldLabels = {
  'overworld': 'الرئيسي',
  'nether': 'النذر',
  'the_end': 'الإند',
};

class Panorama extends StatelessWidget {
  final String dim;
  final Widget child;
  final bool miniature;
  const Panorama(
    this.dim, {
    super.key,
    required this.child,
    this.miniature = false,
  });
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: radius,
    child: Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(child: CustomPaint(painter: _Scene(dim))),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient:
                  miniature
                      ? const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x0010161b),
                          Color(0x1810161b),
                          Color(0xfb101016),
                        ],
                        stops: [0, .38, .86],
                      )
                      : const LinearGradient(
                        colors: [
                          Color(0x0010161b),
                          Color(0x4413121a),
                          Color(0xef101016),
                        ],
                        stops: [0, .37, .83],
                      ),
            ),
          ),
        ),
        child,
      ],
    ),
  );
}

// Hand-drawn, resolution-independent scenery. No per-frame animation or textures.
class _Scene extends CustomPainter {
  final String dim;
  _Scene(this.dim);
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final nether = dim == 'nether', end = dim == 'the_end';
    const w = 132.0, h = 64.0;
    canvas.save();
    canvas.scale(size.width / w, size.height / h);
    final pen = Paint()..isAntiAlias = false;
    void rect(num x, num y, num a, num b, int color) {
      canvas.drawRect(
        Rect.fromLTWH(x.toDouble(), y.toDouble(), a.toDouble(), b.toDouble()),
        pen..color = Color(color),
      );
    }

    final rand = math.Random(
      end
          ? 83
          : nether
          ? 43
          : 72,
    );
    final sky =
        nether
            ? [0xff210f1c, 0xff7d1c33, 0xfffc6347, 0xff3d1623]
            : end
            ? [0xff10111d, 0xff252238, 0xff886477, 0xff22202b]
            : [0xff211729, 0xff903649, 0xffef8571, 0xff201525];
    const field = Rect.fromLTWH(0, 0, w, h);
    canvas.drawRect(
      field,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: sky.map(Color.new).toList(),
          stops: const [0, .40, .69, 1],
        ).createShader(field),
    );
    final glow =
        nether
            ? 0xffff8860
            : end
            ? 0xffdfbdce
            : 0xffffbe90;
    canvas.drawRect(
      field,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.52, -.16),
          radius: .62,
          colors: [Color(glow).withValues(alpha: .45), Colors.transparent],
        ).createShader(field),
    );
    for (int i = 0; i < 45; i++) {
      rect(
        rand.nextInt(100),
        rand.nextInt(37),
        .55,
        .7,
        i % 4 == 0 ? 0xaaffffff : 0x56ffdde0,
      );
    }
    if (!nether) {
      rect(24, 16, 13, 13, end ? 0xffffe9ec : 0xffffd5a6);
      if (end) {
        rect(27, 14, 11, 11, 0xff473548);
        rect(15, 11, 2, .6, 0x99ffffff);
        rect(15.75, 10.3, .55, 2, 0x99ffffff);
      }
      for (int i = 0; i < 9; i++) {
        final x = rand.nextInt(74) - 12, y = rand.nextInt(22) + 9;
        rect(x, y, rand.nextInt(15) + 4, 1, 0x36ffdde3);
        rect(x + 2, y - 1, 6, 1, 0x27ffdde3);
      }
    }
    void ridge(int base, int color, double phase) {
      for (int i = 0; i < 67; i++) {
        final y =
            (base +
                    math.sin(i * .33 + phase) * 4 +
                    math.sin(i * .67 + phase) * 2 +
                    rand.nextInt(2))
                .floor();
        rect(i * 2, y, 2, 68 - y, color);
      }
    }

    if (!end) {
      ridge(36, nether ? 0xffa83230 : 0xff8e4450, 2.2);
      ridge(41, nether ? 0xff701529 : 0xff633344, .8);
      rect(0, 46, w, 18, nether ? 0xffff7245 : 0xff7b3e53);
      for (int i = 0; i < 48; i++) {
        rect(
          21 + rand.nextInt(18) - rand.nextInt(16),
          46 + rand.nextInt(18),
          rand.nextInt(9) + 1,
          .65,
          i % 3 == 0 ? 0x6bffc089 : 0x45441c33,
        );
      }
    }
    if (nether) {
      for (int i = 0; i < 68; i++) {
        final j = rand.nextInt(4) + 4 + (math.sin(i * .3) * 4).round();
        rect(2 * i, 0, 2, j, 0xff301020);
        if (i % 9 == 0) rect(i * 2, j, 1, rand.nextInt(10) + 3, 0xff301020);
      }
      for (final x in [10, 13, 43, 61]) {
        rect(x, 5, 2, 44, 0xfffc5740);
        rect(x, 5, .65, 44, glow);
        rect(x - 2, 48, 6, .7, 0xffffaf6c);
      }
      rect(17, 32, 41, 4, 0xff351321);
      for (final x in [17, 31, 45]) {
        rect(x, 30, 4, 20, 0xff351321);
        rect(x - 2, 35, 8, 3, 0xff351321);
        rect(x + 1, 31, 1, 1, glow);
      }
      rect(39, 21, 11, 12, 0xff37101d);
      rect(38, 19, 13, 3, 0xff37101d);
      for (int i = 0; i < 3; i++) {
        rect(40 + i * 3, 25, 1, 3, glow);
        rect(38 + i * 5, 17, 3, 2, 0xff37101d);
      }
    } else if (end) {
      void island(int x, int y, int a, int color) {
        rect(x, y, a, 3, color);
        rect(x + 2, y - 2, a - 5, 2, 0xffc49aa1);
        for (int i = 1; i < 5; i++) {
          rect(x + 2 * i, y + i * 2, math.max(1, a - i * 4), 2, color);
        }
      }

      island(10, 37, 32, 0xff463449);
      island(43, 27, 18, 0xff55435b);
      island(-6, 19, 16, 0xff392b43);
      for (final p in [(16, 35, 14), (33, 35, 7), (49, 25, 15), (7, 54, 29)]) {
        rect(p.$1, p.$2 - p.$3, 3, p.$3, 0xff191725);
        rect(p.$1, p.$2 - p.$3, 1, p.$3, 0xff312533);
        rect(p.$1, p.$2 - p.$3 - 4, 3, 3, 0xffdf829b);
        rect(p.$1 + 1, p.$2 - p.$3 - 3, 1, 1, 0xfffffbff);
      }
    } else {
      void pine(int x, int y, int height, int color) {
        rect(x, y - height, 1, height, color);
        for (int i = 1; i <= 4; i++) {
          rect(x - i, y - height + i * 2, i * 2 + 1, 3, color);
        }
      }

      rect(0, 43, 20, 5, 0xff43263a);
      rect(39, 43, 42, 4, 0xff43263a);
      for (final x in [1, 6, 12, 40, 45, 64]) {
        pine(x, 44, 12 + rand.nextInt(7), 0xff43263a);
      }
      rect(50, 32, 12, 12, 0xff382031);
      rect(49, 31, 14, 2, 0xff382031);
      for (int i = 0; i < 5; i++) {
        rect(49 + i, 30 - i, 14 - i * 2, 1, 0xff382031);
      }
      rect(58, 25, 2, 5, 0xff382031);
      rect(52, 35, 2, 3, glow);
      rect(57, 35, 2, 3, glow);
      pine(9, 58, 29, 0xff241729);
      pine(3, 57, 21, 0xff241729);
    }
    for (int i = 0; i < 67; i++) {
      final y =
          (end ? 55 : 51) +
          math.min(i, 15) +
          (math.sin(i * .25) * 4).round() -
          (i > 17 ? math.min(19, i - 17) : 0);
      rect(2 * i, y, 2, math.max(0, 70 - y), 0xff1b1423);
    }
    if (nether) {
      for (int i = 0; i < 40; i++) {
        rect(rand.nextInt(63), rand.nextInt(52) + 6, .7, 1.3, 0xdbffbd77);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Scene old) => old.dim != dim;
}
