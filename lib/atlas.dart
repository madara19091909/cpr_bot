import 'navigation.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_database/firebase_database.dart';
import 'data.dart';
import 'admin.dart' show DataView;
import 'design.dart';
import 'events.dart';
import 'kit.dart';
import 'ork.dart';

const dimensions = ['overworld', 'nether', 'the_end'];

class Atlas extends StatefulWidget {
  final Store s;
  final bool admin;
  const Atlas(this.s, {super.key, this.admin = false});
  @override
  State<Atlas> createState() => _AtlasState();
}

class _AtlasState extends State<Atlas> {
  String dim = dimensions.first;
  String? pin;
  bool privateMap = false;
  Future<void> add() async {
    final world = dim;
    final f = await ask(
      context,
      'معلم عام في ${dimensionLabel(dim)}',
      ['اسم المعلم', 'X', 'Z'],
      lengths: [40, 10, 10],
      note: 'شارك مواقع عامة فقط. الإحداثيات والتضاريس حولها ستظهر للأعضاء.',
    );
    if (f == null || !mounted) return;
    final x = int.tryParse(latin(f[1])), z = int.tryParse(latin(f[2]));
    if (x == null || z == null || x.abs() > 30000000 || z.abs() > 30000000) {
      toast(context, 'راجع الإحداثيات');
      return;
    }
    await saveAction(
      context,
      () => widget.s.ref('landmarks').push().set({
        'title': f.first,
        'dim': world,
        'x': x,
        'z': z,
        'at': ServerValue.timestamp,
      }),
    );
  }

  @override
  Widget build(BuildContext c) {
    if (widget.admin && privateMap) {
      return Column(
        children: [
          Padding(
            padding: inset,
            child: OutlinedButton.icon(
              onPressed: () => setState(() => privateMap = false),
              icon: const Icon(Icons.public),
              label: const Text('المعالم العامة'),
            ),
          ),
          Expanded(child: PrivateAtlas(widget.s)),
        ],
      );
    }
    return Watch(widget.s, 'landmarks', (c, list) {
      final markers = Map.fromEntries(
        list.entries.where((e) => obj(e.value)['dim'] == dim),
      );
      final selected =
          pin == null
              ? (markers.isEmpty ? '' : markers.keys.first)
              : (markers.containsKey(pin) ? pin! : '');
      return ListView(
        padding: inset,
        children: [
          SectionStrip(
            index: dimensions.indexOf(dim),
            labels: dimensions.map((e) => dimensionLabel(e)).toList(),
            select:
                (i) => setState(() {
                  dim = dimensions[i];
                  pin = null;
                }),
          ),
          gap,
          if (widget.admin) ...[
            FilledButton.icon(
              onPressed: () => setState(() => privateMap = true),
              icon: const Icon(Icons.lock_outline),
              label: const Text('خريطة الاستكشاف الخاصة بالإدارة'),
            ),
            gap,
            OutlinedButton.icon(
              onPressed: add,
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('نشر معلم للأعضاء'),
            ),
            gap,
          ],
          if (markers.isEmpty)
            const Blank(
              icon: Icons.map_outlined,
              title: 'ماكو معالم منشورة بهذا البُعد',
              detail: 'اختَر بُعد ثاني حتى تشوف معالمه.',
            )
          else ...[
            if (selected == '') ...[
              AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: InteractiveViewer(
                    maxScale: 6,
                    child: CustomPaint(painter: WorldPlot(markers)),
                  ),
                ),
              ),
              gap,
              const Text(
                'مخطط مواقع المعالم العامة. اختر معلماً لعرض تضاريسه الفعلية.',
                style: soft,
              ),
            ] else ...[
              TextButton.icon(
                onPressed: () => setState(() => pin = ''),
                icon: const Icon(Icons.zoom_out_map),
                label: const Text('كل المعالم'),
              ),
              Watch(widget.s, 'terrain/$selected', (c, t) {
                final r = obj(markers[selected]);
                return Tile(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(str(r['title']), style: strong),
                      Text(
                        'X ${r['x']}     Z ${r['z']}',
                        textDirection: TextDirection.ltr,
                      ),
                      if (t.isEmpty ||
                          t['x'] != r['x'] ||
                          t['z'] != r['z'] ||
                          t['dim'] != dim)
                        const Text(
                          'بانتظار قراءة السطح عند تحميل المنطقة في السيرفر',
                          style: soft,
                        )
                      else ...[
                        gap,
                        TerrainPanel(
                          TerrainTile.from(t),
                          key: ValueKey(selected),
                          dim: dim,
                        ),
                        gap,
                        Text(
                          'آخر قراءة: ${dateTimeLabel(t['at'])}',
                          style: soft,
                        ),
                      ],
                    ],
                  ),
                );
              }),
            ],
            gap,
            for (final e in markers.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: const Color(0xff402127),
                  child: Text(
                    '${markers.keys.toList().indexOf(e.key) + 1}',
                    style: const TextStyle(color: crimson),
                  ),
                ),
                title: Text(str(obj(e.value)['title'])),
                subtitle: Text(
                  'X ${obj(e.value)['x']}     Z ${obj(e.value)['z']}',
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.right,
                ),
                onTap: () => setState(() => pin = e.key),
                trailing:
                    widget.admin
                        ? IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            if (await confirmAction(
                                  c,
                                  'إزالة المعلم؟',
                                  'سيختفي من خريطة الأعضاء.',
                                ) &&
                                c.mounted) {
                              await saveAction(
                                c,
                                () => widget.s.root.update({
                                  'landmarks/${e.key}': null,
                                  'terrain/${e.key}': null,
                                }),
                              );
                            }
                          },
                        )
                        : IconButton(
                          tooltip: 'نسخ الموقع',
                          icon: const Icon(Icons.copy, size: 19),
                          onPressed:
                              () => Clipboard.setData(
                                ClipboardData(
                                  text:
                                      '${obj(e.value)['x']} ${obj(e.value)['z']}',
                                ),
                              ),
                        ),
              ),
          ],
        ],
      );
    });
  }
}

class WorldPlot extends CustomPainter {
  final Fields places;
  WorldPlot(this.places);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0xff181719);
    canvas.drawRect(Offset.zero & size, p);
    p.color = line;
    for (int i = 0; i <= 12; i++) {
      final x = i * size.width / 12;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
      canvas.drawLine(Offset(0, x), Offset(size.width, x), p);
    }
    final points =
        places.values
            .map(
              (v) => Offset(
                units(obj(v)['x']).toDouble(),
                units(obj(v)['z']).toDouble(),
              ),
            )
            .toList();
    if (points.isEmpty) return;
    final xs = points.map((v) => v.dx),
        zs = points.map((v) => v.dy),
        lo = xs.reduce(math.min),
        hi = xs.reduce(math.max),
        top = zs.reduce(math.min),
        bottom = zs.reduce(math.max);
    final scale =
        (size.width - 64) / math.max(1, math.max(hi - lo, bottom - top));
    for (final e in points.asMap().entries) {
      final o =
          size.center(Offset.zero) +
          (e.value - Offset((hi + lo) / 2, (top + bottom) / 2)) * scale;
      canvas.drawCircle(o, 17, p..color = const Color(0x44e65d65));
      canvas.drawCircle(o, 12, p..color = crimson);
      final label = TextPainter(
        text: TextSpan(
          text: '${e.key + 1}',
          style: const TextStyle(
            color: ink,
            fontWeight: FontWeight.w900,
            fontSize: 11,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, o - Offset(label.width / 2, label.height / 2));
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(WorldPlot old) => old.places != places;
}

/// Geometry mirrors the bridge's public sample; malformed newer data falls
/// back to the old 9×9 format, never a synthetic image.
class TerrainTile {
  final int side, step;
  final String colors, relief;
  final bool detailed;
  const TerrainTile(
    this.side,
    this.step,
    this.colors,
    this.relief,
    this.detailed,
  );

  factory TerrainTile.from(Fields data) {
    final side = units(data['side']), step = units(data['step']);
    final colors = str(data['colors'], ''), relief = str(data['relief'], '');
    if (side >= 9 &&
        side <= 129 &&
        side.isOdd &&
        step >= 1 &&
        step <= 8 &&
        colors.length == side * side &&
        relief.length == colors.length) {
      return TerrainTile(side, step, colors, relief, true);
    }
    final legacy = str(data['cells'], '');
    return TerrainTile(
      9,
      4,
      legacy.padRight(81, '-').substring(0, 81),
      '',
      false,
    );
  }

  int get known => colors.split('').where((c) => c != '-').length;
  int get area => side * step;
}

class TerrainPanel extends StatelessWidget {
  final TerrainTile tile;
  final String dim;
  const TerrainPanel(this.tile, {super.key, required this.dim});
  @override
  Widget build(BuildContext context) {
    final coverage = (100 * tile.known / (tile.side * tile.side)).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: AspectRatio(
            aspectRatio: 1,
            child: Stack(
              children: [
                Positioned.fill(
                  child: _TerrainViewer(
                    key: ValueKey((dim, tile.side, tile.step)),
                    tile: tile,
                  ),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xd8181818),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.north, size: 18, color: Colors.white),
                          Text(
                            'N',
                            style: TextStyle(color: Colors.white, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 10,
                  left: 10,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      color: const Color(0xd8181818),
                      child: Text(
                        '${tile.area} × ${tile.area} بلوك',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 5,
          children: [
            Tag(
              tile.detailed
                  ? '${tile.side} × ${tile.side} عينة'
                  : 'معاينة قديمة منخفضة الدقة',
            ),
            Tag('تغطية $coverage%'),
            Tag('كل ${tile.step} بلوك'),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (final entry
                in const {
                  'g': 'نباتات',
                  'w': 'ماء',
                  'r': 'صخر',
                  's': 'رمل',
                  'l': 'لافا',
                  '-': 'غير مقروء',
                }.entries)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: Surface.color(entry.key, 2, tile.detailed),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(entry.value, style: soft),
                ],
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          dim == 'nether'
              ? 'السطح الأعلى قد يكون سقف النذر. لا تُعرض طبقات الكهوف.'
              : 'التضاريس المقروءة من العالم فقط. المساحات الداكنة غير محمّلة.',
          style: soft,
        ),
        if (!tile.detailed)
          const Text(
            'انتظر قراءة الجسر الجديد حين تكون المنطقة محمّلة.',
            style: soft,
          ),
      ],
    );
  }
}

class Surface extends CustomPainter {
  final TerrainTile tile;
  final bool marker;
  Surface(this.tile, {this.marker = true});

  static Color color(String key, int relief, bool detailed) {
    const palette = {
      '-': 0xff111315,
      'g': 0xff6f9f4e,
      'f': 0xff335d36,
      'p': 0xff8c9b82,
      'r': 0xff84878a,
      's': 0xffd8c58a,
      'n': 0xffe3edf3,
      'w': 0xff3a71ae,
      'l': 0xffdb5429,
      'o': 0xff98754c,
      'b': 0xffa45d4b,
      'd': 0xff916a46,
      'k': 0xff44454b,
      'c': 0xff8d304b,
      't': 0xff287c76,
      'e': 0xffd7d8a0,
      'a': 0xffa5a6a3,
      'v': 0xff8979b0,
      'y': 0xffd6ac2d,
      'u': 0xff465fa1,
      'h': 0xffdc8635,
      'm': 0xffaa5aa6,
      'i': 0xffe8e5dd,
      'q': 0xff578f3d,
      'j': 0xffd5a5bd,
      'z': 0xff54a4b4,
    };
    final base = Color(palette[key] ?? palette['-']!);
    if (!detailed || key == '-') return base;
    final factor = [0.73, 0.87, 1.0, 1.10, 1.22][relief.clamp(0, 4).toInt()];
    final c = base.toARGB32();
    int channel(int shift) =>
        (((c >> shift) & 255) * factor).round().clamp(0, 255).toInt();
    return Color.fromARGB(255, channel(16), channel(8), channel(0));
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Adjacent private tiles share their final sample column/row.
    final extent = !marker && tile.detailed ? tile.side - 1 : tile.side;
    final width = size.width / extent, height = size.height / extent;
    final paint = Paint()..isAntiAlias = false;
    canvas.drawRect(Offset.zero & size, paint..color = const Color(0xff111315));
    // Cache tones locally and paint contiguous cells once per horizontal run.
    final shades = <int, Color>{};
    int tone(int i) {
      final d = i < tile.relief.length ? tile.relief.codeUnitAt(i) - 48 : 2;
      return (tile.colors.codeUnitAt(i) << 4) | (d < 0 || d > 9 ? 2 : d);
    }

    for (int y = 0; y < extent; y++) {
      final start = y * tile.side;
      int x = 0;
      while (x < extent) {
        final at = start + x, code = tone(at);
        int end = x + 1;
        while (end < extent && tone(start + end) == code) {
          end++;
        }
        paint.color = shades.putIfAbsent(
          code,
          () => color(tile.colors[at], code & 15, tile.detailed),
        );
        canvas.drawRect(
          Rect.fromLTRB(x * width, y * height, end * width, (y + 1) * height),
          paint,
        );
        x = end;
      }
    }
    if (!marker) return;
    final center = size.center(Offset.zero);
    canvas.drawCircle(center, 6, Paint()..color = const Color(0xcc141414));
    canvas.drawCircle(center, 4, Paint()..color = crimson);
    canvas.drawCircle(center, 2, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(Surface old) =>
      old.tile.colors != tile.colors ||
      old.tile.relief != tile.relief ||
      old.tile.side != tile.side ||
      old.tile.detailed != tile.detailed ||
      old.marker != marker;
}

String atlasKey(int x, int z) =>
    'x${x < 0 ? 'n${-x}' : 'p$x'}_z${z < 0 ? 'n${-z}' : 'p$z'}';

class PrivateAtlas extends StatefulWidget {
  final Store s;
  const PrivateAtlas(this.s, {super.key});
  @override
  State<PrivateAtlas> createState() => _PrivateAtlasState();
}

class _PrivateAtlasState extends State<PrivateAtlas> {
  String dim = 'overworld';
  int tx = 0, tz = 0;
  void move(int x, int z) => setState(() {
    tx = x;
    tz = z;
  });
  Future<void> locate() async {
    final values = await ask(
      context,
      'انتقل إلى إحداثيات',
      ['X', 'Z'],
      initial: ['${tx * 128 + 64}', '${tz * 128 + 64}'],
      lengths: [10, 10],
    );
    if (values == null || !mounted) return;
    final x = int.tryParse(latin(values[0])),
        z = int.tryParse(latin(values[1]));
    if (x == null || z == null || x.abs() > 30000000 || z.abs() > 30000000) {
      toast(context, 'راجع الإحداثيات');
      return;
    }
    move((x / 128).floor(), (z / 128).floor());
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: inset,
    children: [
      const Heading(
        'خريطة الاستكشاف',
        'للإدارة فقط • مناطق قرأها السيرفر فعلياً',
      ),
      Wrap(
        spacing: 6,
        children: [
          for (final d in dimensions)
            ChoiceChip(
              label: Text(dimensionLabel(d)),
              selected: dim == d,
              onSelected:
                  (_) => setState(() {
                    dim = d;
                    tx = 0;
                    tz = 0;
                  }),
            ),
        ],
      ),
      gap,
      Row(
        children: [
          Expanded(
            child: Text(
              'X ${tx * 128 + 64}  •  Z ${tz * 128 + 64}',
              textDirection: TextDirection.ltr,
              style: strong,
            ),
          ),
          TextButton.icon(
            onPressed: locate,
            icon: const Icon(Icons.search),
            label: const Text('إحداثيات'),
          ),
        ],
      ),
      AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 6,
            child: Column(
              children: [
                for (var dz = -1; dz <= 1; dz++)
                  Expanded(
                    child: Row(
                      textDirection: TextDirection.ltr,
                      children: [
                        for (var dx = -1; dx <= 1; dx++)
                          Expanded(
                            child: _PrivateTile(
                              key: ValueKey(
                                '$dim/${atlasKey(tx + dx, tz + dz)}',
                              ),
                              store: widget.s,
                              dim: dim,
                              x: tx + dx,
                              z: tz + dz,
                              onOpen: () => move(tx + dx, tz + dz),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'غرب',
            onPressed: () => move(tx - 1, tz),
            icon: const Icon(Icons.arrow_back),
          ),
          IconButton(
            tooltip: 'شمال',
            onPressed: () => move(tx, tz - 1),
            icon: const Icon(Icons.arrow_upward),
          ),
          IconButton(
            tooltip: 'جنوب',
            onPressed: () => move(tx, tz + 1),
            icon: const Icon(Icons.arrow_downward),
          ),
          IconButton(
            tooltip: 'شرق',
            onPressed: () => move(tx + 1, tz),
            icon: const Icon(Icons.arrow_forward),
          ),
        ],
      ),
      const Text(
        '384 × 384 بلوك في العرض الحالي. الخانات الداكنة مناطق لم تُقرأ بعد. التنقل بين المناطق لا يحمّل تشانكات جديدة.',
        style: soft,
      ),
      gap,
      const Text('آخر المناطق المقروءة', style: strong),
      DataView(
        filterKey: 'recentTiles',
        query: widget.s
            .ref('atlasPrivate/$dim')
            .orderByChild('at')
            .limitToLast(8),
        render: (c, value) {
          final rows =
              obj(value).values.map(obj).toList()
                ..sort((a, b) => units(b['at']).compareTo(units(a['at'])));
          if (rows.isEmpty) {
            return const Text(
              'ماكو مسحات خاصة بعد. انتظر حركة اللاعبين وقراءة الجسر.',
              style: soft,
            );
          }
          return Wrap(
            spacing: 6,
            children: [
              for (final v in rows)
                ActionChip(
                  label: Text(
                    'X ${v['x']} • Z ${v['z']}',
                    textDirection: TextDirection.ltr,
                  ),
                  onPressed: () => move(units(v['tx']), units(v['tz'])),
                ),
            ],
          );
        },
      ),
    ],
  );
}

class _PrivateTile extends StatelessWidget {
  final Store store;
  final String dim;
  final int x, z;
  final VoidCallback onOpen;
  const _PrivateTile({
    super.key,
    required this.store,
    required this.dim,
    required this.x,
    required this.z,
    required this.onOpen,
  });
  @override
  Widget build(BuildContext c) =>
      Watch(store, 'atlasPrivate/$dim/${atlasKey(x, z)}', (c, data) {
        return GestureDetector(
          onTap: onOpen,
          child: RepaintBoundary(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (data.isEmpty)
                  const ColoredBox(color: Color(0xff111315))
                else
                  CustomPaint(
                    painter: Surface(TerrainTile.from(data), marker: false),
                  ),
                if (data.isEmpty)
                  const Center(
                    child: Icon(
                      Icons.grid_off,
                      size: 18,
                      color: Color(0xff45484a),
                    ),
                  ),
              ],
            ),
          ),
        );
      });
}

class _TerrainViewer extends StatefulWidget {
  final TerrainTile tile;
  const _TerrainViewer({super.key, required this.tile});
  @override
  State<_TerrainViewer> createState() => _TerrainState();
}

class _TerrainState extends State<_TerrainViewer> {
  final transform = TransformationController();
  @override
  void dispose() {
    transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Stack(
    fit: StackFit.expand,
    children: [
      InteractiveViewer(
        transformationController: transform,
        minScale: 1,
        maxScale: 8,
        child: RepaintBoundary(
          child: CustomPaint(painter: Surface(widget.tile)),
        ),
      ),
      Positioned(
        right: 9,
        top: 9,
        child: IconButton.filledTonal(
          tooltip: 'إرجاع الخريطة لحجمها الأصلي',
          style: IconButton.styleFrom(
            backgroundColor: ink,
            foregroundColor: white,
          ),
          onPressed: () => transform.value = Matrix4.identity(),
          icon: const Icon(Icons.center_focus_strong_rounded, size: 21),
        ),
      ),
    ],
  );
}
