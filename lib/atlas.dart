import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_database/firebase_database.dart';
import 'data.dart';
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
  String dim = dimensions.first, pin = '';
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
  Widget build(BuildContext c) => Watch(widget.s, 'landmarks', (c, list) {
    final markers = Map.fromEntries(
      list.entries.where((e) => obj(e.value)['dim'] == dim),
    );
    final selected = markers.containsKey(pin) ? pin : '';
    return ListView(
      padding: inset,
      children: [
        Wrap(
          spacing: 7,
          children: [
            for (final d in dimensions)
              ChoiceChip(
                label: Text(dimensionLabel(d)),
                showCheckmark: false,
                selected: dim == d,
                onSelected:
                    (_) => setState(() {
                      dim = d;
                      pin = '';
                    }),
              ),
          ],
        ),
        gap,
        if (widget.admin) ...[
          OutlinedButton.icon(
            onPressed: add,
            icon: const Icon(Icons.add_location_alt_outlined),
            label: const Text('نشر معلم للأعضاء'),
          ),
          gap,
        ],
        if (markers.isEmpty)
          const Tile(child: Text('ماكو معالم منشورة لهذا البُعد بعد.'))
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
              'أعلى المخطط شمال. قرّب بإصبعين أو اختَر موقعاً لعرض عينات السطح.',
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
                      AspectRatio(
                        aspectRatio: 1,
                        child: CustomPaint(
                          painter: Surface(str(t['cells'], '')),
                        ),
                      ),
                      gap,
                      Text(
                        '${dateTimeLabel(t['at'])}  •  عيّنة كل 4 بلوكات',
                        style: soft,
                      ),
                      const Text(
                        'الأحمر لافا، الأزرق ماء، الرمادي حجر، الفاتح رمل أو ثلج، الأخضر نباتات. الخانة الداكنة بلا قراءة. يمثّل السطح الأعلى وقد يكون سقف النذر.',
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

class Surface extends CustomPainter {
  final String data;
  Surface(this.data);
  @override
  void paint(Canvas canvas, Size size) {
    const colors = {
      '-': 0xff101010,
      'g': 0xff597458,
      'r': 0xff76747a,
      's': 0xffdfcfb7,
      'l': 0xffc84b42,
      'w': 0xff4d7091,
      'o': 0xff806356,
    };
    final w = size.width / 9;
    for (int i = 0; i < 81; i++) {
      canvas.drawRect(
        Rect.fromLTWH(i % 9 * w, i ~/ 9 * w, w - 1, w - 1),
        Paint()
          ..color = Color(
            colors[i < data.length ? data[i] : '-'] ?? 0xff101010,
          ),
      );
    }
    canvas.drawCircle(size.center(Offset.zero), 5, Paint()..color = white);
  }

  @override
  bool shouldRepaint(Surface old) => old.data != data;
}
