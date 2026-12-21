import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data.dart';
import 'design.dart';
import 'events.dart';
import 'kit.dart';
import 'navigation.dart';
import 'item_textures.dart';
import 'ork.dart' show latin, units, live;
import 'pocket.dart';
import 'world_art.dart';
import 'world_view.dart';

const supplies = {
  'overworld': [
    ('compass', 'بوصلة'),
    ('torch', 'مشاعل'),
    ('bread', 'طعام'),
    ('iron_pickaxe', 'معول'),
    ('water_bucket', 'دلو ماء'),
  ],
  'nether': [
    ('golden_boots', 'قطعة درع ذهبية'),
    ('obsidian', 'أوبسيديان'),
    ('flint_and_steel', 'قدّاحة'),
    ('cobblestone', 'بلوكات للبناء'),
    ('bread', 'طعام'),
  ],
  'the_end': [
    ('ender_pearl', 'لآلئ الإندر'),
    ('water_bucket', 'دلو ماء'),
    ('bow', 'قوس'),
    ('arrow', 'سهام'),
    ('bread', 'طعام'),
  ],
};
(int, int)? portalProjection(String d, int x, int z) {
  if (d == 'overworld') return ((x / 8).floor(), (z / 8).floor());
  if (d == 'nether' && x.abs() <= 3750000 && z.abs() <= 3750000) {
    return (x * 8, z * 8);
  }
  return null;
}

int? axis(String raw) {
  final n = int.tryParse(latin(raw.trim().replaceAll('−', '-')));
  return n == null || n.abs() > 30000000 ? null : n;
}

class Journeys extends StatefulWidget {
  final Store store;
  final String initial;
  final int start;
  const Journeys(
    this.store, {
    this.initial = 'overworld',
    this.start = 0,
    super.key,
  });
  @override
  State<Journeys> createState() => _Journeys();
}

class _Journeys extends State<Journeys> {
  late final book = Pocket.of(widget.store);
  late String d = widget.initial;
  late int tab = widget.start;
  Future<void> mark([Fields? entry]) async {
    final world = d;
    final f = await ask(
      context,
      entry == null ? 'موقع خاص • ${worldNames[world]}' : 'تعديل الموقع',
      ['اسم الموقع', 'X', 'Y', 'Z'],
      initial: [
        for (final k in ['title', 'x', 'y', 'z']) str(entry?[k], ''),
      ],
      lengths: [42, 10, 8, 10],
      note: 'يُحفظ بهذا الجهاز فقط، ولا يظهر على خريطة الأعضاء.',
      submit: 'حفظ',
    );
    if (!mounted || f == null) return;
    final x = axis(f[1]), y = axis(f[2]), z = axis(f[3]);
    if (x == null || y == null || z == null || y.abs() > 4096) {
      toast(context, 'راجع الإحداثيات، لازم تكون أعداد صحيحة');
      return;
    }
    final id = entry?['id'] ?? DateTime.now().microsecondsSinceEpoch;
    await localSave(
      context,
      book.edit((data) {
        final list = book.entries('pins')..removeWhere((e) => e['id'] == id);
        if (list.length >= 100) {
          throw const FormatException('دفترك ممتلئ، احذف أحد المواقع');
        }
        data['pins'] = [
          {'dim': world, 'id': id, 'title': f[0], 'x': x, 'y': y, 'z': z},
          ...list,
        ];
      }),
      'انحفظ الموقع على هذا الجهاز',
    );
  }

  Future<void> remove(Fields p) async {
    if (await confirmAction(context, 'حذف الموقع؟', str(p['title'])) &&
        mounted) {
      await localSave(
        context,
        book.edit(
          (data) =>
              data['pins'] = book.entries('pins')
                ..removeWhere((e) => e['id'] == p['id']),
        ),
      );
    }
  }

  Future<void> addItem() async {
    final key = 'pack/$d';
    final r = await ask(
      context,
      'أضف إلى الحقيبة',
      ['الغرض والكمية'],
      lengths: [55],
      submit: 'إضافة',
    );
    if (!mounted || r == null) return;
    if (book.list(key).contains(r.first) ||
        supplies[d]!.any((e) => e.$2 == r.first)) {
      toast(context, 'الغرض موجود بالفعل');
      return;
    }
    await localSave(context, book.toggle(key, r.first));
  }

  Widget pack() {
    final extra = book.list('pack/$d');
    final all = [...supplies[d]!, for (final e in extra) ('', e)],
        done = book.list('tick/$d');
    final count = all.where((e) => done.contains(e.$2)).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Tile(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      count == all.length ? 'الحقيبة جاهزة' : 'تجهيز الرحلة',
                      style: strong,
                    ),
                  ),
                  Tag('$count من ${all.length}', emphasis: true),
                ],
              ),
              gap,
              LinearProgressIndicator(value: count / all.length, minHeight: 6),
              gap,
              const Text('قائمة تجهّزها بنفسك قبل الرحلة.', style: soft),
              for (final e in all)
                Row(
                  children: [
                    e.$1.isEmpty
                        ? const SizedBox(
                          width: 29,
                          child: Icon(Icons.checklist_rounded, color: muted),
                        )
                        : ItemTextureImage(itemId: e.$1, size: 29),
                    Expanded(
                      child: CheckboxListTile(
                        contentPadding: const EdgeInsetsDirectional.only(
                          start: 12,
                        ),
                        title: Text(
                          e.$2,
                          style: TextStyle(
                            decoration:
                                done.contains(e.$2)
                                    ? TextDecoration.lineThrough
                                    : null,
                            color: done.contains(e.$2) ? muted : white,
                          ),
                        ),
                        value: done.contains(e.$2),
                        onChanged:
                            (_) => localSave(
                              context,
                              book.toggle('tick/$d', e.$2),
                            ),
                      ),
                    ),
                    if (e.$1.isEmpty)
                      IconButton(
                        tooltip: 'حذف الغرض',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          final world = d;
                          localSave(
                            context,
                            book.edit((data) {
                              data['pack/$world'] = book.list('pack/$world')
                                ..remove(e.$2);
                              data['tick/$world'] = book.list('tick/$world')
                                ..remove(e.$2);
                            }),
                          );
                        },
                      ),
                  ],
                ),
              OutlinedButton.icon(
                onPressed: addItem,
                icon: const Icon(Icons.add),
                label: const Text('إضافة غرض'),
              ),
              if (count > 0)
                TextButton(
                  onPressed: () {
                    final world = d;
                    localSave(
                      context,
                      book.edit((data) => data['tick/$world'] = <String>[]),
                    );
                  },
                  child: const Text('تصفير علامات التجهيز'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget pins() {
    final list = book.entries('pins').where((p) => p['dim'] == d);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: mark,
          icon: const Icon(Icons.add_location_alt_outlined),
          label: const Text('حفظ موقع خاص'),
        ),
        gap,
        for (final p in list) ...[
          Builder(
            builder: (c) {
              final mapped = portalProjection(d, units(p['x']), units(p['z']));
              return Tile(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(str(p['title']), style: strong)),
                        IconButton(
                          tooltip: 'تعديل الموقع',
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          onPressed: () => mark(p),
                        ),
                        IconButton(
                          tooltip: 'حذف الموقع',
                          icon: const Icon(Icons.delete_outline, size: 20),
                          onPressed: () => remove(p),
                        ),
                      ],
                    ),
                    SelectableText(
                      'X  ${p['x']}     Y  ${p['y']}     Z  ${p['z']}',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontFamily: 'DamarLatin',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (mapped != null) ...[
                      gap,
                      Text(
                        'المقابل التقريبي في ${d == 'overworld' ? 'النذر' : 'العالم الرئيسي'}',
                        style: soft,
                      ),
                      SelectableText(
                        'X  ${mapped.$1}     Z  ${mapped.$2}',
                        textDirection: TextDirection.ltr,
                      ),
                    ],
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(
                              text: '${p['x']} ${p['y']} ${p['z']}',
                            ),
                          );
                          if (c.mounted) toast(c, 'نُسخت إحداثيات الموقع');
                        },
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: const Text('نسخ الموقع'),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          gap,
        ],
        if (list.isEmpty)
          const Text(
            'بعدك ما حفظت مكان بهذا العالم. سجّل موقع بيتك أو بوابتك حتى ترجعله.',
            style: soft,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: book,
    builder:
        (c, _) => ListView(
          padding: inset,
          children: [
            Panorama(
              d,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 24, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      worldNames[d]!,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Text(
                      'خاص بحسابك على هذا الجهاز',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            gap,
            SectionStrip(
              index: worldIds.indexOf(d),
              select: (i) => setState(() => d = worldIds[i]),
              labels: worldLabels.values.toList(),
            ),
            gap,
            _Board(widget.store, d),
            gap,
            SectionStrip(
              index: tab,
              select: (i) => setState(() => tab = i),
              labels: const ['حقيبتي', 'مواقعي'],
              icons: const [
                Icons.backpack_outlined,
                Icons.location_on_outlined,
              ],
            ),
            gap,
            if (!book.loaded)
              const LinearProgressIndicator()
            else if (!book.available)
              const Text(
                'تعذّر فتح التخزين المحلي، تأكد من تثبيت تحديث أندرويد.',
              )
            else if (tab == 0)
              pack()
            else
              pins(),
          ],
        ),
  );
}

class _Board extends StatefulWidget {
  final Store s;
  final String d;
  const _Board(this.s, this.d);
  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  late final timer = Timer.periodic(const Duration(seconds: 10), (_) {
    if (mounted && TickerMode.of(context)) setState(() {});
  });
  @override
  void initState() {
    super.initState();
    timer;
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Watch(widget.s, 'bankPulse', (c, p) {
    final b = obj(p['worlds']);
    return TravelNotice(widget.d, b, live(p) && b['api'] == 1);
  });
}

class SavedMessages extends StatelessWidget {
  final Store s;
  const SavedMessages(this.s, {super.key});
  @override
  Widget build(BuildContext c) {
    final book = Pocket.of(s);
    return ListenableBuilder(
      listenable: book,
      builder: (c, _) {
        final ids = book.list('saved');
        if (!book.loaded) {
          return const Center(child: CircularProgressIndicator());
        }
        if (ids.isEmpty) {
          return const Blank(
            icon: Icons.bookmark_border_rounded,
            title: 'رسائلك المحفوظة',
            detail:
                'اضغط مطوّلاً على رسالة بالدردشة العامة واختر حفظ. يتخزن رابطها فقط على هذا الجهاز.',
          );
        }
        return ListView.separated(
          padding: inset,
          itemCount: ids.length,
          separatorBuilder: (_, i) => gap,
          itemBuilder: (c, i) {
            final id = ids[i];
            return Tile(
              key: ValueKey(id),
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Watch(
                      s,
                      'community/$id',
                      (c, m) =>
                          m.isEmpty
                              ? const Text('الرسالة ما عادت متاحة', style: soft)
                              : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    str(m['name']),
                                    style: strong.copyWith(color: accent(c)),
                                  ),
                                  Text(dateTimeLabel(m['at']), style: soft),
                                  gap,
                                  SelectableText(str(m['text'])),
                                ],
                              ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'إزالة من المحفوظات',
                    icon: const Icon(Icons.bookmark_remove_outlined),
                    onPressed: () => localSave(c, book.toggle('saved', id)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

const targets = {
  'placed': 'بناء بلوكات',
  'broken': 'كسر بلوكات',
  'distance': 'مسافة تقريبية',
  'joins': 'دخول السيرفر',
  'seconds': 'وقت اللعب بالدقائق',
};
int? measured(Fields stats, String key) {
  final v = stats[key];
  if (v is! num || !v.isFinite || v < 0) return null;
  return key == 'seconds' ? (v / 60).floor() : v.floor();
}

class PersonalGoal extends StatelessWidget {
  final Store s;
  final Fields stats;
  const PersonalGoal(this.s, this.stats, {super.key});
  Future<void> choose(BuildContext c, Pocket book) async {
    final key = await showModalBottomSheet<String>(
      context: c,
      showDragHandle: true,
      builder:
          (d) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: inset,
              children: [
                const Heading(
                  'تحدّي شخصي',
                  'يبدأ العد من آخر إحصائية وصلتك من الجسر.',
                ),
                for (final e in targets.entries)
                  ListTile(
                    title: Text(e.value),
                    subtitle: Text(
                      measured(stats, e.key) == null
                          ? 'بانتظار بيانات السيرفر'
                          : 'المجموع الحالي  •  ${measured(stats, e.key)}',
                    ),
                    enabled: measured(stats, e.key) != null,
                    onTap: () => Navigator.pop(d, e.key),
                  ),
              ],
            ),
          ),
    );
    if (!c.mounted || key == null) return;
    final value = await ask(
      c,
      '${targets[key]}',
      ['الزيادة المطلوبة'],
      initial: [key == 'joins' ? '3' : '100'],
      numeric: {0},
      lengths: [7],
      submit: 'بدء التحدّي',
    );
    if (value == null || !c.mounted) return;
    final n = int.tryParse(latin(value.first));
    if (n == null || n <= 0 || n > 1000000) {
      toast(c, 'اكتب هدفاً صحيحاً بين 1 ومليون');
      return;
    }
    await localSave(
      c,
      book.edit(
        (data) =>
            data['goal'] = [
              {'stat': key, 'base': measured(stats, key), 'need': n},
            ],
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final book = Pocket.of(s);
    return ListenableBuilder(
      listenable: book,
      builder: (c, _) {
        final goal = book.entries('goal').firstOrNull;
        if (goal == null) {
          return Panel([
            Entry(
              Icons.flag_outlined,
              'تحدّي شخصي',
              detail: 'اختار هدفك وتابع تقدّمك من إحصائيات اللعبة.',
              onTap: () => choose(c, book),
            ),
          ]);
        }
        final k = str(goal['stat']),
            need = units(goal['need']),
            base = units(goal['base']),
            total = measured(stats, k);
        final invalid = total == null || total < base || need <= 0;
        final value = invalid ? 0 : total - base;
        return Tile(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.flag_outlined, color: accent(c)),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(targets[k] ?? 'تحدّي شخصي', style: strong),
                  ),
                  if (!invalid)
                    Tag(
                      value >= need ? 'أنجزته' : '$value من $need',
                      emphasis: true,
                    ),
                ],
              ),
              gap,
              if (!invalid)
                LinearProgressIndicator(
                  value: (value / need).clamp(0, 1),
                  minHeight: 6,
                )
              else
                const Text(
                  'العدّاد تغيّر أو ما متوفر. تأكد من الإحصائيات قبل بدء تحدّي جديد.',
                  style: soft,
                ),
              Wrap(
                spacing: 10,
                children: [
                  TextButton(
                    onPressed: () => choose(c, book),
                    child: const Text('هدف جديد'),
                  ),
                  TextButton(
                    onPressed:
                        () => localSave(
                          c,
                          book.edit((data) => data.remove('goal')),
                        ),
                    child: const Text('إزالة'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
