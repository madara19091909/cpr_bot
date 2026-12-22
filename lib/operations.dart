import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'admin.dart';
import 'admin_rally.dart';
import 'admin_worlds.dart';
import 'community.dart';
import 'data.dart';
import 'design.dart';
import 'events.dart';
import 'kit.dart';
import 'ork.dart' show live, units;
import 'rally_model.dart';
import 'rally_art.dart';

typedef HourPoint = ({int start, int? peak});
List<HourPoint> hoursOf(Fields data, DateTime now) {
  final base = DateTime(now.year, now.month, now.day, now.hour);
  final end = now.millisecondsSinceEpoch;
  final peaks = <int, int>{};
  for (final record in data.values) {
    final r = obj(record), t = units(r['at']), count = r['count'];
    if (t <= 0 || t > end || count is! int || count < 0) continue;
    final d = DateTime.fromMillisecondsSinceEpoch(t);
    final key = DateTime(d.year, d.month, d.day, d.hour).millisecondsSinceEpoch;
    if (count > (peaks[key] ?? -1)) peaks[key] = count;
  }
  return List.generate(24, (i) {
    final start = base.subtract(Duration(hours: 23 - i)).millisecondsSinceEpoch;
    return (start: start, peak: peaks[start]);
  });
}

int bestHour(List<HourPoint> slots) {
  int high = -1, at = -1;
  for (int i = 0; i < slots.length; i++) {
    final n = slots[i].peak;
    if (n != null && n >= high) {
      high = n;
      at = i;
    }
  }
  return at;
}

int nextDelay(int start, DateTime now) {
  final hour = DateTime.fromMillisecondsSinceEpoch(start).hour;
  var t = DateTime(now.year, now.month, now.day, hour);
  if (!t.isAfter(now)) t = DateTime(now.year, now.month, now.day + 1, hour);
  return (t.difference(now).inSeconds / 60).ceil().clamp(1, 1440);
}

int pendingIdeas(Fields rows) =>
    rows.values.where((v) => obj(v)['state'] == 'pending').length;
int stalledJobs(Fields rows, int now) =>
    rows.values.where((v) {
      final j = obj(v);
      return const ['running', 'pending'].contains(j['state']) &&
          units(j['at']) > 0 &&
          now - units(j['at']) > 120000;
    }).length;
String shiftText(
  Fields pulse,
  Fields reports,
  Fields ideas,
  Fields jobs,
  DateTime now,
) {
  final r = RallyRound.parse(obj(pulse['rally'])['round']);
  final n = now.millisecondsSinceEpoch;
  final locks = obj(obj(pulse['worlds'])['locks']);
  return [
    'DAMAR  •  ملخص المناوبة',
    dateTimeLabel(n),
    if (live(pulse))
      'المتصلون وقت آخر نبضة  •  ${str(pulse["online"])}'
    else
      'نبضة السيرفر غير متاحة حالياً',
    if (live(pulse) && obj(pulse['worlds'])['api'] == 1)
      'الأبعاد المغلقة  •  ${locks.length}',
    if (r != null)
      'آخر تحدٍّ  •  ${r.plan.name}  ${r.percent}%  •  ${phases[r.phase]}',
    'رسائل مبلّغ عنها ضمن آخر 30  •  ${reports.length}',
    'اقتراحات تنتظر المراجعة ضمن آخر 20  •  ${pendingIdeas(ideas)}',
    'طلبات معلّقة أكثر من دقيقتين ضمن آخر 30  •  ${stalledJobs(jobs, n)}',
  ].join('\n');
}

class Operations extends StatefulWidget {
  final Store store;
  const Operations(this.store, {super.key});
  @override
  State<Operations> createState() => _OperationsState();
}

class _OperationsState extends State<Operations> {
  Store get s => widget.store;
  bool preparing = false;
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && TickerMode.of(context)) setState(() {});
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Future<void> report() async {
    if (preparing) return;
    setState(() => preparing = true);
    const limit = Duration(seconds: 8);
    try {
      final uid = s.uid;
      if ((await s.connection.timeout(limit).first).snapshot.value != true) {
        throw StateError('اتصل بالإنترنت لتحديث الملخص');
      }
      final values = await Future.wait([
        s.ref('bankPulse').get(),
        s.ref('reports').orderByKey().limitToLast(30).get(),
        s.ref('suggestions').orderByKey().limitToLast(20).get(),
        s.ref('jobs').orderByKey().limitToLast(30).get(),
      ]).timeout(limit);
      if (!mounted || s.uid != uid) return;
      final data = values.map((v) => obj(v.value)).toList();
      final copy = shiftText(
        data[0],
        data[1],
        data[2],
        data[3],
        DateTime.now(),
      );
      final yes = await showDialog<bool>(
        context: context,
        builder:
            (d) => AlertDialog(
              title: const Text('ملخص المناوبة'),
              scrollable: true,
              content: Text(
                copy,
                style: const TextStyle(fontSize: 14, height: 1.85),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(d, false),
                  child: const Text('رجوع'),
                ),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(d, true),
                  icon: const Icon(Icons.copy_outlined),
                  label: const Text('نسخ الملخص'),
                ),
              ],
            ),
      );
      if (yes == true && mounted && uid == s.uid) {
        await Clipboard.setData(ClipboardData(text: copy));
        if (mounted) toast(context, 'نسخت الملخص. ما تم إرساله لأي شخص.');
      }
    } on StateError catch (e) {
      if (mounted) toast(context, e.message);
    } catch (e) {
      if (mounted) toast(context, explain(e));
    } finally {
      if (mounted) setState(() => preparing = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    void page(String title, Widget child) => openPage(c, title, child);
    void rallies([int delay = 0]) =>
        page('إدارة التحديات', RallyConsole(s, delay: delay));
    return ListView(
      padding: inset,
      children: [
        Watch(s, 'bankPulse', (c, p) {
          final r = RallyRound.parse(obj(p['rally'])['round']);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (r == null)
                BridgeCard(p)
              else
                InkWell(
                  onTap: () => rallies(),
                  borderRadius: radius,
                  child: RallyHero(
                    r,
                    small: true,
                    fresh: live(p) && obj(p['rally'])['ready'] == true,
                  ),
                ),
              gap,
              Wrap(
                spacing: 7,
                runSpacing: 4,
                children: [
                  FilledButton.icon(
                    onPressed: () => rallies(),
                    icon: const Icon(Icons.flag_outlined, size: 18),
                    label: Text(
                      r != null && r.open ? 'إدارة الجولة' : 'جولة جديدة',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed:
                        () => page('العوالم والتأثيرات', WorldConsole(s)),
                    icon: const Icon(Icons.public_rounded, size: 18),
                    label: const Text('العوالم'),
                  ),
                ],
              ),
            ],
          );
        }),
        const SizedBox(height: 16),
        Watch(
          s,
          'activity',
          (c, v) => Attendance(v, onPlan: rallies),
          limit: 288,
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('صندوق المتابعة', style: strong),
            TextButton.icon(
              onPressed: preparing ? null : report,
              icon: const Icon(Icons.assignment_outlined, size: 18),
              label: Text(preparing ? 'جارٍ التجهيز…' : 'ملخص المناوبة'),
            ),
          ],
        ),
        Tile(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          child: Column(
            children: [
              Watch(
                s,
                'reports',
                (c, v) => _Task(
                  Icons.outlined_flag,
                  'بلاغات الدردشة',
                  v.length,
                  'رسائل مبلّغ عنها • حتى 30',
                  () => page(
                    'البلاغات',
                    ListView(padding: inset, children: [Reports(store: s)]),
                  ),
                ),
                limit: 30,
              ),
              const Divider(height: 1),
              Watch(s, 'suggestions', (c, v) {
                final first =
                    newest(v)
                        .where((e) => obj(e.value)['state'] == 'pending')
                        .firstOrNull;
                return _Task(
                  Icons.lightbulb_outline,
                  'اقتراحات الأعضاء',
                  pendingIdeas(v),
                  'بانتظار المراجعة من آخر 20',
                  () => page(
                    'اقتراحات الأعضاء',
                    Feed(s, 'suggestions', admin: true, focusId: first?.key),
                  ),
                );
              }, limit: 20),
              const Divider(height: 1),
              Watch(
                s,
                'jobs',
                (c, v) => _Task(
                  Icons.timer_outlined,
                  'طلبات متأخرة',
                  stalledJobs(v, DateTime.now().millisecondsSinceEpoch),
                  'أكثر من دقيقتين من آخر 30',
                  () => page('مركز التحكم', ControlPage(store: s)),
                ),
                limit: 30,
              ),
              const Divider(height: 1),
              Watch(
                s,
                'galleryReview',
                (c, v) => _Task(
                  Icons.photo_library_outlined,
                  'مراجعة المعرض',
                  v.length,
                  v.isEmpty
                      ? 'لا توجد لقطة معلّقة'
                      : 'أحدث لقطة تنتظر الاعتماد',
                  () => page(
                    'مراجعة المعرض',
                    Feed(s, 'galleryReview', admin: true),
                  ),
                  single: true,
                ),
                limit: 1,
              ),
            ],
          ),
        ),
        gap,
        const Text(
          'الأعداد تخص عيّنات المتابعة. افتح القسم لمراجعة السجلات الأقدم. الملخص للنسخ يدوياً بدون أسماء أو تفاصيل البلاغات.',
          style: soft,
        ),
      ],
    );
  }
}

class _Task extends StatelessWidget {
  final IconData icon;
  final String title, detail;
  final int n;
  final VoidCallback open;
  final bool single;
  const _Task(
    this.icon,
    this.title,
    this.n,
    this.detail,
    this.open, {
    this.single = false,
  });
  @override
  Widget build(BuildContext c) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    onTap: open,
    leading: Icon(icon, color: n == 0 ? muted : crimson, size: 22),
    title: Text(
      title,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
    ),
    subtitle: Text(detail, style: soft),
    trailing:
        n == 0
            ? const Icon(Icons.check_rounded, color: muted, size: 19)
            : Tag(single ? 'جديد' : '$n', emphasis: true),
  );
}

class Attendance extends StatefulWidget {
  final Fields rows;
  final ValueChanged<int> onPlan;
  const Attendance(this.rows, {required this.onPlan, super.key});
  @override
  State<Attendance> createState() => _AttendanceState();
}

class _AttendanceState extends State<Attendance> {
  int? selected;
  @override
  Widget build(BuildContext c) {
    final now = DateTime.now(),
        slots = hoursOf(widget.rows, now),
        best = bestHour(slots);
    if (best < 0) {
      return const Tile(
        child: Text(
          'ماكو عيّنة حضور بالساعات الـ24 الأخيرة. تظهر القراءات بعد ما يوصل سجل النشاط.',
          style: soft,
        ),
      );
    }
    final manual = slots.indexWhere(
      (x) => x.start == selected && x.peak != null,
    );
    final i = manual >= 0 ? manual : best,
        high = slots[best].peak!,
        slot = slots[i];
    void pick(double x, double width) {
      final index = (x / width * 24).floor().clamp(0, 23);
      if (slots[index].peak != null) {
        setState(() => selected = slots[index].start);
      }
    }

    return Tile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('حضور آخر 24 ساعة', style: strong),
              Text(
                'الذروة  $high',
                style: const TextStyle(
                  color: crimson,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${clock(slot.start)}   •   ${slot.peak} لاعب كحد أعلى',
            style: soft,
          ),
          gap,
          Directionality(
            textDirection: TextDirection.ltr,
            child: LayoutBuilder(
              builder:
                  (c, b) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (x) => pick(x.localPosition.dx, b.maxWidth),
                    onHorizontalDragUpdate:
                        (x) => pick(x.localPosition.dx, b.maxWidth),
                    child: SizedBox(
                      height: 68,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final e in slots.asMap().entries)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 1.5,
                                ),
                                child: Semantics(
                                  label:
                                      '${clock(e.value.start)} • ${e.value.peak ?? "بلا بيانات"}',
                                  selected: e.key == i,
                                  button: e.value.peak != null,
                                  onTap:
                                      e.value.peak == null
                                          ? null
                                          : () => setState(
                                            () => selected = e.value.start,
                                          ),
                                  child: Container(
                                    height:
                                        e.value.peak == null
                                            ? 2
                                            : 5 +
                                                62 *
                                                    (e.value.peak! /
                                                        (high == 0 ? 1 : high)),
                                    decoration: BoxDecoration(
                                      color:
                                          e.key == i
                                              ? crimson
                                              : e.value.peak == null
                                              ? line
                                              : e.key == best
                                              ? const Color(0xffc75b6b)
                                              : const Color(0xff77505c),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
            ),
          ),
          const SizedBox(height: 6),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final index in [0, 8, 16, 23])
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        clock(slots[index].start),
                        style: soft.copyWith(
                          fontFamily: 'DamarLatin',
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'اختَر ساعة من الأعمدة. الفراغ يعني ما عدنا عيّنة.',
            style: soft,
          ),
          TextButton.icon(
            onPressed:
                () => widget.onPlan(nextDelay(slot.start, DateTime.now())),
            icon: const Icon(Icons.schedule_rounded, size: 18),
            label: Text('تجهيز جولة للساعة ${clock(slot.start)}'),
          ),
        ],
      ),
    );
  }
}
