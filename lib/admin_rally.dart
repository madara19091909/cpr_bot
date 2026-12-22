import 'dart:async';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'admin_worlds.dart';
import 'data.dart';
import 'design.dart';
import 'events.dart';
import 'kit.dart';
import 'ork.dart' show units, whole;
import 'rally.dart';
import 'rally_art.dart';
import 'rally_model.dart';
import 'item_textures.dart';

class RallyConsole extends StatefulWidget {
  final Store store;
  final int delay;
  const RallyConsole(this.store, {this.delay = 0, super.key});
  @override
  State<RallyConsole> createState() => _RallyConsoleState();
}

class _RallyConsoleState extends State<RallyConsole> {
  late final StreamSubscription<DatabaseEvent> clockSub;
  late final Timer refresh;
  int stamp = 0, tab = 0;
  bool busy = false;
  String note = '';
  @override
  void initState() {
    super.initState();
    clockSub = widget.store
        .ref('snapshot/at')
        .onValue
        .listen(
          (e) {
            final before = freshWorld(stamp);
            stamp = units(e.snapshot.value);
            if (mounted && before != freshWorld(stamp)) setState(() {});
          },
          onError: (_) {
            if (mounted) setState(() => stamp = 0);
          },
        );
    refresh = Timer.periodic(const Duration(seconds: 6), (_) {
      if (mounted && TickerMode.of(context)) setState(() {});
    });
  }

  @override
  void dispose() {
    clockSub.cancel();
    refresh.cancel();
    super.dispose();
  }

  Future<void> run(Fields b, Fields payload, String title, String line) async {
    if (busy) return;
    final rev = units(b['rev']);
    if (!await confirmAction(context, title, line) || !mounted || busy) return;
    setState(() {
      busy = true;
      note = 'بانتظار نتيجة الجسر…';
    });
    try {
      final v = await worldRequest(
        widget.store,
        payload,
        rev,
        stamp,
        rally: true,
      );
      note =
          (v['state'] == 'done' ? 'تأكيد الجسر  •  ' : 'تعذّر التنفيذ  •  ') +
          str(v['result']);
      if (v['state'] == 'done') tab = 0;
    } on TimeoutException {
      note = 'ما وصل تأكيد التنفيذ. راجع سجل الطلبات قبل تكرار العملية.';
    } on StateError catch (e) {
      note = e.message;
    } catch (e) {
      note = explain(e);
    } finally {
      if (mounted) {
        setState(() => busy = false);
        toast(context, note);
      }
    }
  }

  @override
  Widget build(BuildContext c) => Watch(widget.store, 'snapshot/rallyOps', (
    c,
    b,
  ) {
    final ok = b['ready'] == true && freshWorld(stamp) && !busy,
        r = RallyRound.parse(b['round']),
        running = r?.open ?? false;
    final phase = r?.phase;
    Widget action(
      IconData icon,
      String label,
      String op,
      String message, {
      int? extra,
    }) {
      return OutlinedButton.icon(
        onPressed:
            ok
                ? () => run(
                  b,
                  {'op': op, 'id': r?.id, if (extra != null) 'minutes': extra},
                  '$label؟',
                  message,
                )
                : null,
        icon: Icon(icon, size: 18),
        label: Text(label),
      );
    }

    final logs = seq(b['log']).map(obj);
    return ListView(
      key: PageStorageKey('manage/${r?.id}/$running/$tab'),
      padding: inset,
      children: [
        if (b['api'] != 1) ...[
          const Heading(
            'بانتظار جسر التحديات',
            'ثبّت تحديث الجسر 1.0.9 ثم تأكد من وصول بيانات السيرفر.',
          ),
        ] else if (!freshWorld(stamp) || b['ready'] != true) ...[
          Tile(
            child: Text(
              !freshWorld(stamp)
                  ? 'تعذّر تحديث السيرفر. الأوامر مقفلة مؤقتاً.'
                  : 'تحقق من أحداث اللعبة والتخزين في سجل الجسر.',
            ),
          ),
          gap,
        ],
        if (note.isNotEmpty) ...[Text(note, style: soft), gap],
        if (r != null && running) ...[
          RallyHero(r, fresh: freshWorld(stamp)),
          gap,
        ],
        RallyTabs(
          [running ? 'الجولة' : 'جولة جديدة', 'النتائج', 'العمليات'],
          tab,
          (i) => setState(() => tab = i),
        ),
        gap,
        if (tab == 0 && running && r != null) ...[
          if (widget.delay > 0 && note.isEmpty) ...[
            const Text(
              'أكو جولة قائمة. انتظر نهايتها قبل ما تجدول جولة ثانية. ما حجزنا الموعد.',
              style: soft,
            ),
            gap,
          ],
          Tile(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${phases[phase]}  •  ${r.people} مشارك', style: strong),
                if (phase == 'scheduled')
                  Text('تبدأ ${dateTimeLabel(r.start)}', style: soft),
                if (phase != 'paused')
                  Text('تنتهي ${dateTimeLabel(r.until)}', style: soft),
                gap,
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    if (phase == 'running')
                      action(
                        Icons.pause_circle_outline,
                        'إيقاف مؤقت',
                        'pause',
                        'يتوقّف احتساب الوقت والمساهمات إلى أن تستأنف الجولة.',
                      ),
                    if (phase == 'paused')
                      action(
                        Icons.play_circle_outline,
                        'استئناف',
                        'resume',
                        'يتابع الفريق من نفس التقدّم والوقت المتبقي.',
                      ),
                    if (phase != 'scheduled' &&
                        units(r.raw['minutes']) <= 10065)
                      action(
                        Icons.more_time_rounded,
                        'تمديد 15 د',
                        'extend',
                        'راح نضيف 15 دقيقة للوقت المتبقي.',
                        extra: 15,
                      ),
                    TextButton.icon(
                      onPressed:
                          ok
                              ? () => run(
                                b,
                                {'op': 'cancel', 'id': r.id},
                                'إلغاء جولة ${r.id}؟',
                                'ينتهي التحدّي وينحفظ التقدّم بالسجل بدون منح أوسمة. ما تقدر تستأنفه بعد الإلغاء.',
                              )
                              : null,
                      icon: const Icon(Icons.stop_circle_outlined, size: 18),
                      label: const Text('إلغاء الجولة'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          gap,
          GoalTiles(r),
          gap,
          OutlinedButton.icon(
            onPressed:
                () => openPage(c, 'ساحة الفريق', RallyPage(widget.store)),
            icon: const Icon(Icons.visibility_outlined),
            label: const Text('معاينة لوحة الأعضاء'),
          ),
        ] else if (tab == 0)
          RallyBuilder(
            key: ValueKey(r?.id),
            previous: r,
            delay: widget.delay,
            enabled: ok,
            battle: b['battle'] == true,
            launch:
                (args, detail) => run(
                  b,
                  args,
                  args['delay'] == 0 ? 'إطلاق التحدّي؟' : 'جدولة التحدّي؟',
                  detail,
                ),
          ),
        if (tab == 1) RallyHistory(b),
        if (tab == 2) ...[
          const Heading(
            'آخر عمليات التحدّي',
            'آخر عشر عمليات. راجع مركز التحكم لمعرفة صاحب الطلب ونتيجته.',
          ),
          if (logs.isEmpty) const Text('ماكو عمليات بعد', style: soft),
          if (logs.isNotEmpty)
            Panel([
              for (final x in logs)
                Entry(
                  Icons.history_rounded,
                  str(x['text']),
                  detail: 'جولة ${x["id"]}  •  ${dateTimeLabel(x["at"])}',
                ),
            ]),
        ],
      ],
    );
  });
}

class RallyBuilder extends StatefulWidget {
  final bool enabled, battle;
  final RallyRound? previous;
  final int delay;
  final void Function(Fields, String) launch;
  const RallyBuilder({
    super.key,
    required this.enabled,
    required this.battle,
    required this.launch,
    this.previous,
    this.delay = 0,
  });
  @override
  State<RallyBuilder> createState() => _RallyBuilderState();
}

class _RallyBuilderState extends State<RallyBuilder> {
  String kind = 'beacon';
  int scale = 1, minutes = 60;
  late int delay = widget.delay;
  List<int> targets = List.of(plans['beacon']!.targets);
  Plan get plan => plans[kind]!;
  void preset(String k, int i) {
    setState(() {
      kind = k;
      scale = i;
      targets =
          plan.targets.map((n) => (n * const [.5, 1, 2][i]).ceil()).toList();
    });
  }

  Future<void> edit() async {
    final fields = await ask(
      context,
      'تخصيص الجولة',
      [
        for (final k in plan.tasks) goals[k]!.name,
        'المدة بالدقائق',
        'تأخير البداية بالدقائق',
      ],
      initial: [...targets, '$minutes', '$delay'].map((x) => '$x').toList(),
      numeric: {0, 1, 2, 3, 4},
      lengths: [4, 4, 4, 5, 4],
      note:
          'كل هدف من 1 إلى 5000. المدة من دقيقة إلى 7 أيام. التأخير من صفر إلى 1440 دقيقة.',
      submit: 'تطبيق على المسودة',
    );
    if (!mounted || fields == null) return;
    final values = fields.map(whole).toList();
    if (values.take(3).any((n) => n < 1 || n > 5000) ||
        values[3] < 1 ||
        values[3] > 10080 ||
        values[4] < 0 ||
        values[4] > 1440 ||
        !RegExp(r'^[0-9٠-٩]+$').hasMatch(fields.last)) {
      toast(context, 'راجع الأعداد والمدّة والتأخير. ما غيّرنا المسودة.');
      return;
    }
    setState(() {
      scale = -1;
      targets = values.take(3).toList();
      minutes = values[3];
      delay = values[4];
    });
  }

  void start() {
    final args = <String, dynamic>{
      'op': 'start',
      'kind': kind,
      'goals': targets,
      'minutes': minutes,
      'delay': delay,
    };
    final tasks = [
      for (int i = 0; i < 3; i++)
        '${goals[plan.tasks[i]]!.name}  •  ${targets[i]}',
    ];
    widget.launch(
      args,
      '${plan.name}\n${tasks.join("\n")}\n\n${delay == 0 ? "تبدأ الآن" : "تبدأ بعد ${minutesLabel(delay)}"}  •  المدّة ${minutesLabel(minutes)}.\nيرسل الجسر إعلاناً للاعبين داخل السيرفر.',
    );
  }

  Widget choices(
    String title,
    int selected,
    Map<int, String> options,
    ValueChanged<int> set,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: strong),
        const SizedBox(height: 7),
        Wrap(
          spacing: 7,
          runSpacing: 3,
          children: [
            for (final e in options.entries)
              ChoiceChip(
                showCheckmark: false,
                label: Text(e.value),
                selected: selected == e.key,
                onSelected: (_) => set(e.key),
              ),
          ],
        ),
        gap,
      ],
    );
  }

  @override
  Widget build(BuildContext c) {
    final last = widget.previous, locked = kind == 'keep' && !widget.battle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RallyArt(
          kind,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 25),
            child: FractionallySizedBox(
              widthFactor: .57,
              alignment: Alignment.centerRight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    plan.name,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    plan.story,
                    style: const TextStyle(fontSize: 13, color: white),
                  ),
                ],
              ),
            ),
          ),
        ),
        gap,
        Wrap(
          spacing: 7,
          runSpacing: 3,
          children: [
            for (final e in plans.entries)
              ChoiceChip(
                label: Text(e.value.name, style: const TextStyle(fontSize: 12)),
                showCheckmark: false,
                selected: kind == e.key,
                onSelected: (_) => preset(e.key, scale < 0 ? 1 : scale),
              ),
          ],
        ),
        gap,
        if (locked) ...[
          const Text(
            'حدث هزيمة الوحوش غير متاح في الجسر. اختر مساراً آخر.',
            style: soft,
          ),
          gap,
        ],
        Tile(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(child: Text('حجم التحدّي', style: strong)),
                  TextButton.icon(
                    onPressed: edit,
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('تخصيص'),
                  ),
                ],
              ),
              Wrap(
                spacing: 7,
                runSpacing: 3,
                children: [
                  for (final e
                      in const ['خفيف', 'متوسط', 'كبير'].asMap().entries)
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text(e.value),
                      selected: scale == e.key,
                      onSelected: (_) => preset(kind, e.key),
                    ),
                ],
              ),
              gap,
              for (final e in plan.tasks.asMap().entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      ItemTextureImage(
                        itemId: goals[e.value]!.texture,
                        size: 23,
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(goals[e.value]!.name)),
                      Text(
                        '${targets[e.key]}',
                        style: const TextStyle(
                          fontFamily: 'DamarLatin',
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        gap,
        choices('مدة التحدّي', minutes, {
          for (final n in <int>{15, 30, 60, 180, minutes}) n: minutesLabel(n),
        }, (v) => setState(() => minutes = v)),
        choices('وقت البداية', delay, {
          0: 'الآن',
          for (final n in <int>{5, 15, 60, delay})
            if (n > 0) n: 'بعد ${minutesLabel(n)}',
        }, (v) => setState(() => delay = v)),
        FilledButton.icon(
          onPressed: widget.enabled && !locked ? start : null,
          icon: const Icon(Icons.flag_outlined),
          label: const Text('مراجعة الجولة'),
        ),
        if (last != null)
          TextButton.icon(
            onPressed:
                () => setState(() {
                  kind = last.kind;
                  targets = List.of(last.targets);
                  scale = -1;
                  minutes = units(last.raw['minutes']).clamp(1, 10080);
                  delay = 0;
                }),
            icon: const Icon(Icons.restart_alt),
            label: const Text('نسخ إعدادات الجولة السابقة'),
          ),
        gap,
        const Text(
          'الجولة تستخدم توقيت الخادم الفعلي، حتى وهو مطفأ. وقّف الجولة مؤقتاً قبل إغلاق السيرفر إذا تريد تحافظ على الوقت المتبقي. راقب التأكيد قبل إغلاق الصفحة.',
          style: soft,
        ),
      ],
    );
  }
}
