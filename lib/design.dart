import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;

const ink = Color(0xff0c0d10),
    panel = Color(0xff17181d),
    raised = Color(0xff222329),
    line = Color(0xff303137),
    muted = Color(0xffb0b1ba),
    white = Color(0xfff6f6f8),
    crimson = Color(0xffff6573);
const edition = '0.4.0-dev.2.4';
const eyebrow = TextStyle(
  fontFamily: 'DamarLatin',
  fontSize: 11,
  fontWeight: FontWeight.w700,
  letterSpacing: 1.9,
  color: crimson,
  height: 1.45,
);
const radius = BorderRadius.all(Radius.circular(19));

Color brandAccent(String raw) {
  final n = int.tryParse(raw.replaceFirst('#', ''), radix: 16);
  if (n == null || n < 0 || n > 0xffffff || n == 0xe65d65) return crimson;
  final r = (n >> 16) & 255, g = (n >> 8) & 255, b = n & 255;
  if (r >= 205 &&
      g >= 65 &&
      g <= 160 &&
      b >= 65 &&
      b <= 160 &&
      r - g >= 55 &&
      r - b >= 55) {
    final value = Color(0xff000000 | n);
    if (value.computeLuminance() > .22) return value;
  }
  return crimson;
}

Color accent(BuildContext c) => Theme.of(c).colorScheme.primary;
ThemeData design(Color primary) {
  OutlineInputBorder edge(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: color, width: width),
      );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(15));
  const label = TextStyle(
    fontFamily: 'Damar',
    fontFamilyFallback: ['DamarLatin'],
    fontSize: 14,
    height: 1.55,
    fontWeight: FontWeight.w700,
  );
  return ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    fontFamily: 'Damar',
    fontFamilyFallback: const ['DamarLatin'],
    scaffoldBackgroundColor: ink,
    canvasColor: ink,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.dark,
    ).copyWith(
      primary: primary,
      onPrimary: ink,
      surface: panel,
      onSurface: white,
      onSurfaceVariant: muted,
      secondary: primary,
      onSecondary: ink,
      error: crimson,
      outline: line,
      outlineVariant: line,
      surfaceContainerLow: panel,
      surfaceContainer: panel,
      surfaceContainerHigh: raised,
      surfaceContainerHighest: raised,
      primaryContainer: const Color(0xff4b222c),
      secondaryContainer: const Color(0xff43242a),
      onPrimaryContainer: white,
      onSecondaryContainer: white,
      surfaceTint: Colors.transparent,
    ),
    textTheme: const TextTheme(
      bodySmall: TextStyle(color: muted, fontSize: 12, height: 1.55),
      bodyMedium: TextStyle(color: white, fontSize: 14, height: 1.6),
      bodyLarge: TextStyle(color: white, fontSize: 15, height: 1.55),
      titleLarge: TextStyle(
        color: white,
        fontWeight: FontWeight.bold,
        fontSize: 22,
        height: 1.5,
      ),
      titleMedium: TextStyle(
        color: white,
        fontWeight: FontWeight.bold,
        fontSize: 16,
        height: 1.55,
      ),
      labelLarge: label,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: ink,
      centerTitle: false,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontFamily: 'Damar',
        fontFamilyFallback: ['DamarLatin'],
        color: white,
        fontWeight: FontWeight.bold,
        height: 1.5,
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: white,
      unselectedLabelColor: muted,
      labelStyle: label,
      dividerColor: line,
      indicatorColor: primary,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: panel,
      hintStyle: const TextStyle(
        color: muted,
        fontSize: 14,
        fontFamily: 'Damar',
        fontFamilyFallback: ['DamarLatin'],
      ),
      labelStyle: const TextStyle(color: muted),
      prefixIconColor: muted,
      suffixIconColor: muted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: edge(line),
      enabledBorder: edge(line),
      focusedBorder: edge(primary, 1.4),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: shape,
        textStyle: label,
        foregroundColor: ink,
        backgroundColor: primary,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        foregroundColor: white,
        shape: shape,
        side: const BorderSide(color: line),
        textStyle: label,
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: panel,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: panel,
      modalBackgroundColor: panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      dragHandleColor: muted,
    ),
    dividerColor: line,
    dividerTheme: const DividerThemeData(color: line, thickness: .8),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: Border(),
      collapsedShape: Border(),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: primary,
      linearTrackColor: raised,
      borderRadius: BorderRadius.circular(8),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: panel,
      selectedColor: primary.withValues(alpha: .14),
      side: const BorderSide(color: line),
      shape: const StadiumBorder(),
      showCheckmark: false,
      secondaryLabelStyle: label.copyWith(fontSize: 13, color: white),
      labelStyle: const TextStyle(
        fontFamily: 'Damar',
        fontFamilyFallback: ['DamarLatin'],
        color: white,
        fontWeight: FontWeight.w600,
        fontSize: 13,
        height: 1.55,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: raised,
      contentTextStyle: TextStyle(
        color: white,
        fontFamily: 'Damar',
        fontFamilyFallback: ['DamarLatin'],
        height: 1.6,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
  );
}

class Tile extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const Tile({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });
  @override
  Widget build(BuildContext c) => DecoratedBox(
    decoration: BoxDecoration(
      color: panel,
      borderRadius: radius,
      border: Border.all(color: line, width: .8),
    ),
    child: Padding(padding: padding, child: child),
  );
}

class Mark extends StatelessWidget {
  final double size;
  const Mark({super.key, this.size = 52});
  @override
  Widget build(BuildContext c) => Semantics(
    label: 'DAMAR',
    image: true,
    child: CustomPaint(size: Size.square(size), painter: _Brand(accent(c))),
  );
}

class _Brand extends CustomPainter {
  final Color color;
  _Brand(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.translate((size.width - s) / 2, (size.height - s) / 2);
    canvas.scale(s / 40);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 40, 40),
        const Radius.circular(12),
      ),
      Paint()..color = color,
    );
    final path =
        Path()
          ..moveTo(9, 9)
          ..lineTo(24, 9)
          ..lineTo(32, 17)
          ..lineTo(32, 24)
          ..lineTo(25, 31)
          ..lineTo(9, 31)
          ..lineTo(9, 19)
          ..lineTo(15, 19)
          ..lineTo(15, 25)
          ..lineTo(22, 25)
          ..lineTo(26, 21)
          ..lineTo(26, 19)
          ..lineTo(22, 15)
          ..lineTo(9, 15)
          ..close();
    canvas.drawPath(path, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_Brand old) => old.color != color;
}

class Blank extends StatelessWidget {
  final IconData icon;
  final String title, detail;
  final Widget? action;
  const Blank({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
  });
  @override
  Widget build(BuildContext c) => Center(
    child: SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(15),
            decoration: const BoxDecoration(
              color: raised,
              borderRadius: radius,
            ),
            child: Icon(icon, color: accent(c), size: 29),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: Theme.of(c).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          if (detail.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: const TextStyle(color: muted, fontSize: 13),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    ),
  );
}

class Heading extends StatelessWidget {
  final String title, detail;
  const Heading(this.title, this.detail, {super.key});
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(c).textTheme.titleLarge),
        if (detail.isNotEmpty)
          Text(detail, style: const TextStyle(color: muted, fontSize: 13)),
      ],
    ),
  );
}

class Tag extends StatelessWidget {
  final String text;
  final bool emphasis;
  const Tag(this.text, {super.key, this.emphasis = false});
  @override
  Widget build(BuildContext c) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: emphasis ? accent(c).withValues(alpha: .14) : raised,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: emphasis ? accent(c) : white,
        fontSize: 11.5,
        height: 1.5,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

void toast(BuildContext c, String text) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 3)),
    );
}

/// An original voxel landscape. The background is a separate paint boundary
/// so a live counter can change without repainting the terrain.
class Skyline extends StatelessWidget {
  const Skyline({super.key});
  @override
  Widget build(BuildContext c) => const RepaintBoundary(
    child: CustomPaint(painter: _SkyPainter(), size: Size.infinite),
  );
}

class _SkyPainter extends CustomPainter {
  const _SkyPainter();
  @override
  void paint(Canvas c, Size s) {
    if (s.isEmpty) return;
    final r = Offset.zero & s;
    final p = Paint()..isAntiAlias = false;
    c.save();
    c.clipRect(r);
    c.drawRect(
      r,
      p
        ..shader = const RadialGradient(
          center: Alignment(-.48, -.15),
          radius: .8,
          colors: [
            Color(0xffef615c),
            Color(0xff8a3045),
            Color(0xff391f34),
            Color(0xff181b29),
          ],
          stops: [0, .27, .67, 1],
        ).createShader(r),
    );
    p.shader = null;
    final u = math.min(s.width / 70, s.height / 26);
    void block(double x, double y, double w, double h, int col) {
      c.drawRect(Rect.fromLTWH(x, y, w, h), p..color = Color(col));
    }

    for (int i = 0; i < 33; i++) {
      block(
        ((i * 71) % 101) / 101 * s.width,
        ((i * i * 17) % 53) / 110 * s.height,
        i % 4 == 0 ? 2 : 1,
        1,
        0x8affd6d5,
      );
    }
    final x = s.width * .255, y = s.height * .38;
    block(x - 3.4 * u, y - 3.4 * u, 6.8 * u, 6.8 * u, 0xffffc09e);
    block(x - 2.9 * u, y - 2.9 * u, 5.8 * u, 5.8 * u, 0xffffd7b8);
    for (final a in [
      (0.04, .31, 8),
      (0.28, .44, 11),
      (.43, .23, 8),
      (.59, .42, 7),
      (.82, .32, 6),
    ]) {
      block(a.$1 * s.width, a.$2 * s.height, a.$3 * u, u * .65, 0x35ffe6cc);
      block(
        a.$1 * s.width + u * 2,
        a.$2 * s.height - u * .52,
        u * 3,
        u * .52,
        0x35ffe6cc,
      );
    }
    void ridge(List<int> levels, int color, int top) {
      for (int i = 0; i < levels.length; i++) {
        final h = levels[i] * s.height / 26, w = s.width / levels.length;
        block(i * w, s.height - h, w + .5, h, color);
        block(i * w, s.height - h, w + .5, u * .54, top);
      }
    }

    ridge(
      [
        14,
        15,
        16,
        14,
        12,
        12,
        10,
        11,
        9,
        10,
        12,
        12,
        14,
        16,
        17,
        15,
        15,
        13,
        11,
        12,
        14,
        15,
        14,
        11,
        12,
        12,
        15,
        18,
        19,
        19,
        17,
        15,
        16,
        14,
        14,
        16,
      ],
      0xff773044,
      0xffae424e,
    );
    ridge(
      [
        13,
        12,
        12,
        10,
        8,
        7,
        6,
        6,
        7,
        9,
        8,
        9,
        11,
        10,
        12,
        12,
        11,
        10,
        9,
        9,
        10,
        11,
        12,
        14,
        12,
        11,
        10,
        12,
        14,
        12,
        13,
      ],
      0xff412238,
      0xff69293e,
    );
    void fir(double pos, double ground, double scale) {
      final b = pos * s.width, t = ground * s.height, k = u * scale;
      block(b - k * .55, t - 7 * k, k * 1.1, 8 * k, 0xff191724);
      for (int i = 0; i < 3; i++) {
        final w = (i + 1) * k;
        block(b - w, t - (9 - 2 * i) * k, w * 2, 2.4 * k, 0xff191724);
        block(b - w * .65, t - (10 - 2 * i) * k, w * 1.3, 1 * k, 0xff191724);
      }
    }

    fir(.045, .69, .95);
    fir(.115, .81, .7);
    fir(.425, .84, .79);
    fir(.5, .78, .94);
    fir(.57, .72, .53);
    fir(.9, .68, 1.2);
    fir(.98, .63, .85);
    ridge(
      [
        10,
        9,
        7,
        5,
        5,
        4,
        3,
        3,
        3,
        4,
        5,
        5,
        5,
        4,
        5,
        7,
        7,
        8,
        8,
        9,
        10,
        11,
        10,
        9,
        10,
        10,
        11,
        12,
      ],
      0xff191724,
      0xff271b2c,
    );
    c.restore();
  }

  @override
  bool shouldRepaint(_SkyPainter old) => false;
}

class BannerPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const BannerPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });
  @override
  Widget build(BuildContext c) => ClipRRect(
    borderRadius: radius,
    child: Stack(
      children: [
        const Positioned.fill(child: Skyline()),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0x05121118),
                  Color(0xea171620),
                  Color(0xff17171e),
                ],
                stops: [0, .58, 1],
              ),
            ),
          ),
        ),
        Padding(padding: padding, child: child),
      ],
    ),
  );
}
