import 'dart:async';
import 'dart:convert';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'data.dart';
import 'design.dart';
import 'events.dart';
import 'kit.dart';
import 'navigation.dart';
import 'ork.dart' show units, latin;
import 'world_view.dart';
import 'world_art.dart';

bool freshWorld(int at) {
  final age = DateTime.now().millisecondsSinceEpoch - at;
  return at > 0 && age >= -15000 && age <= 25000;
}

// Acknowledging a database write is not an execution receipt.
Future<Fields> worldRequest(
  Store s,
  Fields payload,
  int rev,
  int at, {
  bool rally = false,
}) async {
  const wait = Duration(seconds: 7);
  final uid = s.uid;
  if (!freshWorld(at) ||
      (await s.connection.timeout(wait).first).snapshot.value != true) {
    throw StateError('الاتصال غير جاهز، انتظر وصول بيانات جديدة');
  }
  final role = await s.ref('roles/$uid').get().timeout(wait);
  if (role.value != 'admin' || s.uid != uid) {
    throw StateError('الصلاحية غير متاحة');
  }
  final prefix = rally ? 'rally/1' : 'worlds/1';
  final text = '$prefix ${jsonEncode({...payload, 'rev': rev, 'seenAt': at})}';
  if (text.length > 500 || text.contains('§')) {
    throw StateError('راجع النص وطوله');
  }
  if (!freshWorld(at)) throw StateError('انتهت صلاحية البيانات، أعد المحاولة');
  final ref = s.ref('jobs').push();
  await ref
      .set({
        'uid': uid,
        'kind': 'observerAction',
        'text': text,
        'state': 'pending',
        'at': ServerValue.timestamp,
      })
      .timeout(wait);
  final event = await ref.onValue
      .timeout(const Duration(seconds: 22))
      .firstWhere((e) {
        final r = obj(e.snapshot.value);
        return r['uid'] == uid &&
            r['text'] == text &&
            (r['state'] == 'failed' || r['state'] == 'done');
      });
  return obj(event.snapshot.value);
}

class WorldConsole extends StatefulWidget {
  final Store store;
  const WorldConsole(this.store, {super.key});
  @override
  State<WorldConsole> createState() => _Console();
}

class _Console extends State<WorldConsole> {
  Store get s => widget.store;
  String dim = 'nether', note = '';
  int tab = 0, stamp = 0;
  bool busy = false, ok = false;
  late final Timer _timer;
  late final StreamSubscription<DatabaseEvent> _clock;
  @override
  void initState() {
    super.initState();
    _clock = s
        .ref('snapshot/at')
        .onValue
        .listen(
          (e) {
            final old = freshWorld(stamp);
            stamp = units(e.snapshot.value);
            if (mounted && old != freshWorld(stamp)) setState(() {});
          },
          onError: (_) {
            if (mounted) setState(() => stamp = 0);
          },
        );
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted && TickerMode.of(context)) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _clock.cancel();
    super.dispose();
  }

  Future<void> run(
    Fields b,
    Fields payload,
    String title,
    String detail,
  ) async {
    if (!mounted || busy) return;
    if (!await confirmAction(context, title, detail) || !mounted || busy) {
      return;
    }
    setState(() {
      busy = true;
      ok = false;
      note = 'بانتظار تأكيد الجسر…';
    });
    try {
      final result = await worldRequest(s, payload, units(b['rev']), stamp);
      if (!mounted) return;
      ok = result['state'] == 'done';
      note =
          (ok ? 'تأكيد الجسر  •  ' : 'تعذّر التنفيذ  •  ') +
          str(result['result']);
    } on TimeoutException {
      note = 'النتيجة غير مؤكّدة. راجع سجل الطلبات في مركز التحكم قبل تكرارها.';
    } on StateError catch (e) {
      note = e.message;
    } catch (e) {
      note = explain(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<List<Fields>?> players() async {
    try {
      final list =
          seq(
            (await s
                .ref('snapshot/worldRoster')
                .get()
                .timeout(const Duration(seconds: 6))).value,
          ).map(obj).where((p) => p['name'] != null).toList();
      if (mounted) return list;
    } catch (e) {
      if (mounted) toast(context, explain(e));
    }
    return null;
  }

  Future<void> setHome(Fields b) async {
    final roster = await players();
    if (!mounted || roster == null) return;
    final pick = await showModalBottomSheet<Fields>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder:
          (c) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: inset,
              children: [
                const Heading(
                  'اختيار نقطة الرجوع',
                  'خلي اللاعب يوقف بمكان عام وآمن، على أرض صلبة بعيد عن البوابات. أي لاعب يدخل عالماً مغلقاً يرجع لهذا المكان.',
                ),
                if (roster.isEmpty)
                  const Text('ادخل السيرفر أولاً، ثم افتح الاختيار مرة ثانية.'),
                for (final p in roster)
                  Builder(
                    builder: (c) {
                      final h = obj(p['spot']), d = h['dim'];
                      final allowed =
                          worldIds.contains(d) && obj(b['locks'])[d] == null;
                      return ListTile(
                        enabled: allowed,
                        leading: Icon(
                          allowed
                              ? Icons.location_on_outlined
                              : Icons.lock_outline,
                        ),
                        title: Text(str(p['name'])),
                        subtitle: Text(
                          '${worldNames[d] ?? 'غير متاح'}  •  ${site(h)}',
                        ),
                        onTap: allowed ? () => Navigator.pop(c, p) : null,
                      );
                    },
                  ),
              ],
            ),
          ),
    );
    if (pick == null || !mounted) return;
    final h = obj(pick['spot']);
    await run(
      b,
      {'op': 'home', 'name': pick['name'], 'spot': h},
      'تثبيت نقطة الرجوع؟',
      '${worldNames[h['dim']]}  •  ${site(h)}\nكل من يرجع راح يعرف مكانها. لا تختار قاعدة خاصة.',
    );
  }

  Future<void> lock(Fields b) async {
    final selected = dim;
    final data = await showModalBottomSheet<Fields>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _RuleEditor(dim: selected),
    );
    if (data == null || !mounted) return;
    await run(
      b,
      data,
      'إغلاق ${worldNames[selected]}؟',
      'الموجودون حالياً حسب آخر لقطة  •  ${units(obj(b['counts'])[selected])}\n${span(data['minutes'])}  •  ${str(data['reason'], 'بدون سبب معلن')}\nيرجع الموجودون والداخلون إلى ${worldNames[obj(b['home'])['dim']]}. يشمل هذا الإجراء الإدارة أيضاً.',
    );
  }

  Future<void> add(Fields b) async {
    final roster = await players();
    if (!mounted || roster == null) return;
    final data = await showModalBottomSheet<Fields>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _RuleEditor(roster: roster),
    );
    if (data == null || !mounted) return;
    final same = rules(b).any(
      (r) =>
          r['fx'] == data['fx'] &&
          r['target'] == data['target'] &&
          r['name'] == data['name'],
    );
    await run(
      b,
      data,
      same ? 'تحديث التأثير الموجود؟' : 'تفعيل التأثير؟',
      '${buffs[data['fx']]?.$1}  •  مستوى ${data['level']}\n${targetLabel(data)}  •  ${span(data['minutes'])}\n${data['particles'] == true ? 'الجزيئات ظاهرة' : 'الجزيئات مخفية'}',
    );
  }

  List<Widget> gates(Fields b, bool enabled) {
    final h = obj(b['home']), locks = obj(b['locks']), lock = obj(locks[dim]);
    final canLock = h.isNotEmpty && b['ready'] == true && dim != h['dim'];
    return [
      WorldDeck(
        b,
        dim,
        (d) => setState(() => dim = d),
        fresh: freshWorld(stamp),
      ),
      gap,
      Tile(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(worldNames[dim]!, style: strong),
            const SizedBox(height: 5),
            Text(
              lock.isNotEmpty
                  ? '${str(lock['reason'], 'مغلق بقرار الإدارة')}  •  ${whenEnds(lock, gate: true)}'
                  : dim == h['dim']
                  ? 'هذا عالم الرجوع. انقل النقطة لعالم آخر قبل إغلاقه.'
                  : !canLock
                  ? 'ثبّت نقطة رجوع متاحة في عالم مفتوح أولاً.'
                  : 'يشمل الإغلاق اللاعبين الموجودين وأي شخص يدخل لاحقاً.',
              style: soft,
            ),
            gap,
            if (lock.isNotEmpty)
              FilledButton.icon(
                onPressed:
                    enabled
                        ? () => run(
                          b,
                          {'op': 'open', 'dim': dim},
                          'فتح ${worldNames[dim]}؟',
                          'راح يقدر الجميع يدخلون من جديد.',
                        )
                        : null,
                icon: const Icon(Icons.lock_open),
                label: const Text('فتح العالم'),
              )
            else
              FilledButton.icon(
                onPressed: enabled && canLock ? () => this.lock(b) : null,
                icon: const Icon(Icons.lock_outline),
                label: const Text('إغلاق العالم'),
              ),
          ],
        ),
      ),
      gap,
      Panel([
        Entry(
          Icons.my_location_rounded,
          'نقطة الرجوع',
          detail:
              h.isEmpty
                  ? 'اختيار من موقع لاعب متصل'
                  : '${worldNames[h['dim']]}  •  ${site(h)}\n${b['ready'] != true
                      ? 'تعذّر الوصول للنقطة'
                      : b['held'] == true
                      ? 'متاحة ومحمّلة'
                      : 'متاحة الآن، التحميل المستمر غير مؤكّد'}',
          onTap: enabled ? () => setHome(b) : null,
        ),
        if (locks.isNotEmpty)
          Entry(
            Icons.lock_open_rounded,
            'فتح كل العوالم',
            detail: 'إلغاء جميع الإغلاقات',
            onTap:
                enabled
                    ? () => run(
                      b,
                      {'op': 'openAll'},
                      'فتح كل العوالم؟',
                      'يشمل الإغلاقات المؤقتة والمستمرة.',
                    )
                    : null,
          ),
      ]),
      gap,
      Text(
        'منذ تشغيل الجسر  •  ${units(b['returned'])} عملية رجوع  •  ${units(b['waiting'])} بانتظار النقل',
        style: soft,
      ),
    ];
  }

  List<Widget> grants(Fields b, bool enabled) {
    final items = rules(b);
    return [
      Panorama(
        'the_end',
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('تأثيرات السيرفر', style: strong),
              const SizedBox(height: 5),
              Text(
                '${items.length} من 16 قاعدة مفعّلة',
                style: soft.copyWith(color: white),
              ),
            ],
          ),
        ),
      ),
      gap,
      FilledButton.icon(
        onPressed: enabled && items.length <= 16 ? () => add(b) : null,
        icon: const Icon(Icons.add),
        label: const Text('إضافة تأثير'),
      ),
      gap,
      if (items.isNotEmpty)
        Panel([
          for (final r in items)
            BuffLine(
              r,
              stop:
                  enabled
                      ? () => run(
                        b,
                        {'op': 'stop', 'key': r['key']},
                        'إيقاف التجديد؟',
                        '${buffs[r['fx']]?.$1}  •  ${targetLabel(r)}\nينتهي أثر الجسر خلال 320 تكة بحد أقصى.',
                      )
                      : null,
            ),
        ]),
      if (items.isNotEmpty)
        TextButton(
          onPressed:
              enabled
                  ? () => run(
                    b,
                    {'op': 'stopAll'},
                    'إيقاف كل التأثيرات؟',
                    'يتوقف تجديد تأثيرات الإدارة وتبقى تأثيرات الجرعات.',
                  )
                  : null,
          child: const Text('إيقاف تجديد الكل'),
        ),
      const Text(
        'يشمل التأثير الداخلين لاحقاً حتى تنتهي مدته. عند التداخل تتجدد القاعدة الأقوى. عند الإيقاف يبقى الأثر قرابة 16 ثانية بسرعة اللعب العادية.',
        style: soft,
      ),
    ];
  }

  @override
  Widget build(BuildContext c) => Watch(s, 'snapshot/worldOps', (c, b) {
    if (b['api'] != 1) {
      return const Blank(
        icon: Icons.extension_outlined,
        title: 'بانتظار جسر العوالم',
        detail: 'حدّث سكربتات الجسر إلى 1.0.8 وشغّل السيرفر.',
      );
    }
    final fresh = freshWorld(stamp), enabled = fresh && !busy;
    return ListView(
      key: const PageStorageKey('console/worlds'),
      padding: inset,
      children: [
        SectionStrip(
          index: tab,
          select: (v) => setState(() => tab = v),
          labels: const ['العوالم', 'التأثيرات', 'السجل'],
          icons: const [
            Icons.public,
            Icons.auto_awesome_outlined,
            Icons.history,
          ],
        ),
        gap,
        if (!fresh) ...[
          const Text(
            'انقطع تحديث الجسر. التحكم متوقف حتى تعود المزامنة.',
            style: TextStyle(color: crimson),
          ),
          gap,
        ],
        if (str(b['issue'], '').isNotEmpty) ...[
          Text(str(b['issue']), style: const TextStyle(color: crimson)),
          gap,
        ],
        if (note.isNotEmpty) ...[
          Tile(
            child: Row(
              children: [
                Icon(
                  busy
                      ? Icons.hourglass_top
                      : ok
                      ? Icons.check_circle_outline
                      : Icons.error_outline,
                  color: ok ? white : crimson,
                ),
                const SizedBox(width: 9),
                Expanded(child: Text(note)),
                if (!busy)
                  IconButton(
                    onPressed: () => setState(() => note = ''),
                    icon: const Icon(Icons.close, size: 18),
                  ),
              ],
            ),
          ),
          gap,
        ],
        if (tab == 0)
          ...gates(b, enabled)
        else if (tab == 1)
          ...grants(b, enabled)
        else ...[
          const Heading(
            'آخر التغييرات',
            'آخر 12 تغييراً حفظها الجسر. تظهر الطلبات المتعذرة أيضاً بمركز التحكم.',
          ),
          if (seq(b['history']).isEmpty)
            const Text('ماكو تغييرات بعد', style: soft),
          Panel([
            for (final v in seq(b['history']).map(obj))
              Entry(
                Icons.history,
                str(v['text']),
                detail: dateTimeLabel(v['at']),
              ),
          ]),
        ],
      ],
    );
  });
}

const effectPresets = <String, (String, String, int, int)>{
  'جولة كهوف': ('night_vision', 'overworld', 1, 15),
  'استكشاف النذر': ('fire_resistance', 'nether', 1, 15),
  'رحلة الإند': ('slow_falling', 'the_end', 1, 5),
  'وقت البناء': ('haste', 'all', 2, 60),
  'سباق قصير': ('speed', 'all', 2, 5),
};
String span(Object? minutes) => minutes == 0 ? 'حتى الإلغاء' : '$minutes دقيقة';

class _RuleEditor extends StatefulWidget {
  final String? dim;
  final List<Fields> roster;
  const _RuleEditor({this.dim, this.roster = const []});
  @override
  State<_RuleEditor> createState() => _Editor();
}

class _Editor extends State<_RuleEditor> {
  final why = TextEditingController(), custom = TextEditingController();
  String fx = 'night_vision', target = 'all';
  String? player, error;
  int level = 1, time = 15;
  bool particles = false;
  @override
  void dispose() {
    why.dispose();
    custom.dispose();
    super.dispose();
  }

  void save() {
    final minutes = time < 0 ? int.tryParse(latin(custom.text.trim())) : time;
    if (minutes == null || minutes < (time < 0 ? 1 : 0) || minutes > 10080) {
      setState(() => error = 'أدخل من دقيقة إلى 10080 دقيقة');
      return;
    }
    if (target == 'player' && player == null) {
      setState(() => error = 'اختر لاعباً متصلاً');
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      'minutes': minutes,
      if (widget.dim != null) ...{
        'op': 'lock',
        'dim': widget.dim,
        'reason': why.text.trim(),
      } else ...{
        'op': 'grant',
        'fx': fx,
        'target': target,
        if (target == 'player') 'name': player,
        'level': level,
        'particles': particles,
      },
    });
  }

  @override
  Widget build(BuildContext c) {
    final gate = widget.dim != null;
    final cap = buffs[fx]!.$3;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          18,
          0,
          18,
          16 + MediaQuery.viewInsetsOf(c).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              gate ? 'إغلاق ${worldNames[widget.dim]}' : 'تأثير جديد',
              style: Theme.of(c).textTheme.titleLarge,
            ),
            gap,
            if (gate)
              TextField(
                controller: why,
                maxLength: 72,
                decoration: const InputDecoration(
                  labelText: 'سبب الإغلاق للأعضاء • اختياري',
                ),
              )
            else ...[
              const Text('إعدادات سريعة قابلة للتعديل', style: soft),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final e in effectPresets.entries)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 7),
                        child: ActionChip(
                          avatar: Icon(buffs[e.value.$1]!.$2, size: 17),
                          label: Text(e.key),
                          onPressed:
                              () => setState(() {
                                fx = e.value.$1;
                                target = e.value.$2;
                                level = e.value.$3;
                                time = e.value.$4;
                                player = null;
                                particles = false;
                                error = null;
                                custom.clear();
                              }),
                        ),
                      ),
                  ],
                ),
              ),
              gap,
              DropdownButtonFormField<String>(
                key: ValueKey('fx-$fx'),
                isExpanded: true,
                initialValue: fx,
                decoration: const InputDecoration(labelText: 'التأثير'),
                items: [
                  for (final e in buffs.entries)
                    DropdownMenuItem(
                      value: e.key,
                      child: Row(
                        children: [
                          Icon(e.value.$2, size: 20, color: crimson),
                          const SizedBox(width: 10),
                          Expanded(child: Text(e.value.$1)),
                        ],
                      ),
                    ),
                ],
                onChanged:
                    (v) => setState(() {
                      fx = v!;
                      level = 1;
                    }),
              ),
              gap,
              DropdownButtonFormField<String>(
                isExpanded: true,
                key: ValueKey('who-$target'),
                initialValue: target,
                decoration: const InputDecoration(labelText: 'المستفيدون'),
                items: [
                  for (final e
                      in {
                        'all': 'الكل',
                        ...worldNames,
                        'player': 'لاعب محدد',
                      }.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged:
                    (v) => setState(() {
                      target = v!;
                      error = null;
                    }),
              ),
              gap,
              if (target == 'player') ...[
                if (widget.roster.isEmpty)
                  const Text('ماكو لاعبين متصلين', style: soft)
                else
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: player,
                    decoration: const InputDecoration(labelText: 'اسم اللاعب'),
                    items: [
                      for (final p in widget.roster)
                        DropdownMenuItem(
                          value: str(p['name']),
                          child: Text(str(p['name'])),
                        ),
                    ],
                    onChanged: (v) => setState(() => player = v),
                  ),
                gap,
              ],
              if (cap > 1) ...[
                const Text('المستوى', style: strong),
                Wrap(
                  spacing: 8,
                  children: [
                    for (int i = 1; i <= cap; i++)
                      ChoiceChip(
                        selected: level == i,
                        label: Text('$i'),
                        onSelected: (_) => setState(() => level = i),
                      ),
                  ],
                ),
                gap,
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('إظهار الجزيئات'),
                value: particles,
                onChanged: (v) => setState(() => particles = v),
              ),
            ],
            const Text('المدة', style: strong),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: [
                for (final e
                    in const {
                      5: '5 دقائق',
                      15: '15 دقيقة',
                      60: 'ساعة',
                      0: 'حتى الإلغاء',
                      -1: 'تخصيص',
                    }.entries)
                  ChoiceChip(
                    selected: time == e.key,
                    label: Text(e.value),
                    onSelected:
                        (_) => setState(() {
                          time = e.key;
                          error = null;
                        }),
                  ),
              ],
            ),
            if (time == -1) ...[
              gap,
              TextField(
                controller: custom,
                keyboardType: TextInputType.number,
                maxLength: 5,
                decoration: const InputDecoration(
                  labelText: 'بالدقائق • حتى أسبوع',
                ),
              ),
            ],
            if (error != null)
              Text(error!, style: const TextStyle(color: crimson)),
            gap,
            FilledButton(onPressed: save, child: const Text('مراجعة الطلب')),
          ],
        ),
      ),
    );
  }
}
