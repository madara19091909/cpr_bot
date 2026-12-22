import 'team_poster.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'admin.dart';
import 'data.dart';
import 'design.dart';
import 'events.dart';
import 'item_textures.dart';
import 'kit.dart';
import 'ork.dart' show live, units;
import 'rally_art.dart';
import 'rally_model.dart';

class RallyLink extends StatelessWidget {
  final Store store;
  final LiveConfig? config;
  final Fields pulse;
  const RallyLink(this.store, this.pulse, {this.config, super.key});
  @override
  Widget build(BuildContext c) {
    final board = obj(pulse['rally']);
    final round = RallyRound.parse(board['round']);
    void open() => openPage(c, 'ساحة الفريق', RallyPage(store, config: config));
    if (board['api'] != 1) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child:
          round == null
              ? Tile(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Entry(
                  Icons.flag_outlined,
                  'ساحة الفريق',
                  detail: 'تعرّف على تحديات السيرفر',
                  onTap: open,
                ),
              )
              : Semantics(
                button: true,
                label: 'افتح ساحة الفريق',
                child: InkWell(
                  key: const ValueKey('rally-open'),
                  onTap: open,
                  borderRadius: radius,
                  child: RallyHero(
                    round,
                    small: true,
                    fresh: live(pulse) && board['ready'] == true,
                  ),
                ),
              ),
    );
  }
}

class RallyPage extends StatefulWidget {
  final Store store;
  final LiveConfig? config;
  final int? fromRound;
  const RallyPage(this.store, {super.key, this.config, this.fromRound});
  @override
  State<RallyPage> createState() => _RallyPageState();
}

class _RallyPageState extends State<RallyPage> {
  int tab = 0;
  late final Timer ticker;
  Store get s => widget.store;
  @override
  void initState() {
    super.initState();
    ticker = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && TickerMode.of(context)) setState(() {});
    });
  }

  @override
  void dispose() {
    ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Watch(s, 'bankPulse', (c, p) {
    final board = obj(p['rally']);
    final r = RallyRound.parse(board['round']);
    final online = live(p) && board['ready'] == true;
    final now = DateTime.now().millisecondsSinceEpoch;
    final canJoin = online && r != null && r.open && r.left(now) > 0;
    final from = widget.fromRound;
    return ListView(
      padding: inset,
      key: PageStorageKey('rally/${r?.id}/$tab'),
      children: [
        if (!online) ...[
          Text(
            board['api'] != 1
                ? 'تحتاج تحديث الجسر إلى 1.0.9 ووصول نبضة السيرفر.'
                : !live(p)
                ? 'انقطع التحديث. المعروض آخر لقطة وصلت.'
                : 'توقفت مزامنة التحدّي. تواصل مع الإدارة.',
            style: soft,
          ),
          gap,
        ],
        if (from != null && from != r?.id) ...[
          Text('نداء الجولة $from قديم. المعروض آخر جولة متاحة.', style: soft),
          gap,
        ],
        if (r != null) ...[
          RallyHero(r, fresh: online),
          gap,
          RallyTabs(
            const ['المهمات', 'الفريق', 'السجل'],
            tab,
            (i) => setState(() => tab = i),
          ),
          gap,
          if (tab == 0) ...[
            if (r.open) ...[
              FilledButton.icon(
                onPressed: canJoin ? () => instructions(c) : null,
                icon: const Icon(Icons.sports_esports_outlined),
                label: const Text('شلون أشارك؟'),
              ),
              gap,
            ] else ...[
              Tile(
                child: Row(
                  children: [
                    Icon(
                      r.phase == 'won'
                          ? Icons.emoji_events
                          : Icons.flag_outlined,
                      color: crimson,
                      size: 34,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        r.phase == 'won'
                            ? 'أنجز الفريق الأهداف الثلاثة. لكل مساهم وسام في سجل اللعبة.'
                            : 'أُغلقت الجولة. تقدر تشوف النتيجة بسجل الفريق.',
                      ),
                    ),
                  ],
                ),
              ),
              gap,
            ],
            Row(
              children: [
                const Expanded(child: Text('أهداف الجولة', style: strong)),
                IconButton(
                  tooltip: 'بطاقة الفريق',
                  onPressed:
                      () => openPage(
                        c,
                        'بطاقة الفريق',
                        TeamPoster(r, units(p['at'])),
                      ),
                  icon: const Icon(
                    Icons.add_photo_alternate_outlined,
                    color: crimson,
                  ),
                ),
                Tag('${r.done} من 3'),
              ],
            ),
            gap,
            GoalTiles(r),
            gap,
            const Text(
              'اضغط أي هدف حتى تشوف شنو ينحسب. كل هدف يمثّل ثلث التقدّم. الرسم يتغيّر بالتطبيق فقط، وأغراضك تبقى عندك.',
              style: soft,
            ),
            if (r.open)
              TextButton.icon(
                onPressed: () => setState(() => tab = 1),
                icon: const Icon(Icons.groups_outlined),
                label: const Text('نسّق دورك ويا الفريق'),
              ),
          ],
          if (tab == 1) ...[
            if (r.open && widget.config?.community == true) ...[
              _Crew(s, r, canJoin, widget.config!, key: ValueKey(r.id)),
              gap,
            ],
            const Text('لوحة المساهمين', style: strong),
            const SizedBox(height: 6),
            const Text(
              'يظهر هنا اللي اختاروا عرض اسمهم فقط. كل هدف إله 100 نقطة تُقسّم حسب حصّة اللاعب، والنقاط ما إلها قيمة بأورك.',
              style: soft,
            ),
            gap,
            DataView(
              query: s.ref('playerNames/${s.uid}'),
              render: (c, value) => ScoreTable(r, str(value, '')),
            ),
            gap,
            TextButton.icon(
              onPressed: () => instructions(c),
              icon: const Icon(Icons.privacy_tip_outlined),
              label: const Text('المشاركة وخصوصية الاسم'),
            ),
          ],
          if (tab == 2) RallyHistory(board),
        ] else ...[
          const Heading(
            'دليل التحديات',
            'بعد ما بدأت جولة. هذي المسارات المتاحة للإدارة.',
          ),
          for (final entry in plans.entries) ...[
            RallyArt(
              entry.key,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 30, 15, 30),
                child: FractionallySizedBox(
                  alignment: Alignment.centerRight,
                  widthFactor: .57,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entry.value.name, style: strong),
                      Text(
                        entry.value.tasks
                            .map((k) => goals[k]!.name)
                            .join(' • '),
                        style: soft,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            gap,
          ],
          OutlinedButton(
            onPressed: () => instructions(c),
            child: const Text('شلون أشارك؟'),
          ),
          if (seq(board['history']).isNotEmpty) RallyHistory(board),
        ],
      ],
    );
  });
}

class RallyTabs extends StatelessWidget {
  final List<String> labels;
  final int tab;
  final ValueChanged<int> pick;
  const RallyTabs(this.labels, this.tab, this.pick, {super.key});
  @override
  Widget build(BuildContext c) => DecoratedBox(
    decoration: BoxDecoration(
      color: panel,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (final e in labels.asMap().entries)
            Expanded(
              child: Semantics(
                selected: e.key == tab,
                button: true,
                child: Material(
                  color:
                      e.key == tab
                          ? const Color(0xff47262f)
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(13),
                  child: InkWell(
                    onTap: () => pick(e.key),
                    borderRadius: BorderRadius.circular(13),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 45),
                      child: Center(
                        child: Text(
                          e.value,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: e.key == tab ? crimson : muted,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

void instructions(BuildContext c) {
  showModalBottomSheet<void>(
    context: c,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder:
        (d) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: inset,
            children: [
              const Heading(
                'من شات اللعبة',
                'انسخ الأمر والصقه داخل سيرفر اللعبة. ما تحتاج تكتب شرطة مائلة. المشاركة اختيارية بكل جولة.',
              ),
              for (final pair in const [
                ('!team join', 'أشارك بدون عرض اسمي'),
                ('!team show', 'أعرض اسمي ومساهمتي وعدد أوسمتي بلوحة الجولة'),
                ('!team', 'أشوف تقدّمي وأوسمتي'),
                ('!team hide', 'أخفي اسمي وأبقى مشارك'),
                ('!team leave', 'أنسحب وأخفي اسمي'),
              ]) ...[
                Material(
                  color: panel,
                  borderRadius: radius,
                  child: ListTile(
                    title: Text(
                      pair.$2,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      pair.$1,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: crimson,
                        fontFamily: 'DamarLatin',
                      ),
                    ),
                    trailing: const Icon(Icons.copy_rounded),
                    onTap: () async {
                      try {
                        await Clipboard.setData(ClipboardData(text: pair.$1));
                        if (d.mounted) {
                          Navigator.pop(d);
                          if (c.mounted) {
                            toast(c, 'تم النسخ. الصق الأمر في شات اللعبة.');
                          }
                        }
                      } catch (_) {
                        if (d.mounted) toast(d, 'تعذّر النسخ');
                      }
                    },
                  ),
                ),
                const SizedBox(height: 7),
              ],
              const Text(
                'اللعب بوضع البقاء فقط. الحد 32 هوية في الجولة. الانسحاب يوقف العد وتبقى المساهمة السابقة ضمن المجموع. الأوسمة تخص آخر خمس جولات.',
                style: soft,
              ),
              gap,
              const Text(
                'الإخفاء يخص لوحة الفريق. رسائل التنسيق اللي تنشرها من التطبيق عامة باسم حسابك.',
                style: soft,
              ),
            ],
          ),
        ),
  );
}

class GoalTiles extends StatelessWidget {
  final RallyRound round;
  const GoalTiles(this.round, {super.key});
  @override
  Widget build(BuildContext c) => Tile(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
    child: Column(
      children: [
        for (int i = 0; i < 3; i++) ...[
          if (i > 0) const Divider(height: 1),
          Builder(
            builder: (c) {
              final g = goals[round.plan.tasks[i]]!,
                  count = round.counts[i],
                  total = round.targets[i],
                  done = count == total;
              return InkWell(
                borderRadius: radius,
                onTap:
                    () => showDialog<void>(
                      context: c,
                      builder:
                          (d) => AlertDialog(
                            title: Text(g.name),
                            content: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(g.detail),
                                gap,
                                Text(
                                  done
                                      ? 'كمل الفريق هذا الهدف.'
                                      : 'باقي ${total - count}. سجّل مشاركتك بشات اللعبة قبل ما تبدأ.',
                                  style: soft,
                                ),
                              ],
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(d),
                                child: const Text('تمام'),
                              ),
                            ],
                          ),
                    ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: ink,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: ItemTextureImage(itemId: g.texture, size: 30),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              children: [
                                Text(
                                  g.name,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '$count / $total',
                                  textDirection: TextDirection.ltr,
                                  style: const TextStyle(
                                    fontFamily: 'DamarLatin',
                                    fontWeight: FontWeight.bold,
                                    color: muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            LinearProgressIndicator(
                              minHeight: 5,
                              borderRadius: BorderRadius.circular(7),
                              value: count / total,
                              backgroundColor: line,
                              color: done ? white : crimson,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 9),
                      Icon(
                        done
                            ? Icons.check_circle_rounded
                            : Icons.chevron_left_rounded,
                        color: done ? white : muted,
                        size: 19,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ],
    ),
  );
}

class ScoreTable extends StatelessWidget {
  final RallyRound round;
  final String player;
  const ScoreTable(this.round, this.player, {super.key});
  @override
  Widget build(BuildContext c) {
    final rows = round.ranking;
    if (rows.isEmpty) {
      return const Tile(
        child: Text(
          'ماكو لاعب اختار يظهر اسمه حالياً. تقدر تشارك باسم مخفي وتراجع تقدّمك بالأمر !team.',
          style: soft,
        ),
      );
    }
    return Tile(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
      child: Column(
        children: [
          for (final e in rows.asMap().entries) ...[
            if (e.key > 0) const Divider(height: 1),
            Builder(
              builder: (c) {
                final row = e.value, me = row['name'] == player;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 17,
                        backgroundColor:
                            e.key == 0 ? const Color(0xff4c2830) : raised,
                        child: Text(
                          '${e.key + 1}',
                          style: TextStyle(
                            fontFamily: 'DamarLatin',
                            fontSize: 13,
                            color: e.key == 0 ? crimson : white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              str(row['name']),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'DamarLatin',
                                fontWeight: FontWeight.bold,
                                color: me ? crimson : white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 10,
                              children: [
                                for (final a
                                    in seq(
                                      row['counts'],
                                    ).take(3).toList().asMap().entries)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ItemTextureImage(
                                        itemId:
                                            goals[round.plan.tasks[a.key]]!
                                                .texture,
                                        size: 15,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(str(a.value), style: soft),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${units(row["points"])} نقطة',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text('${units(row["marks"])} وسام', style: soft),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class RallyHistory extends StatelessWidget {
  final Fields board;
  const RallyHistory(this.board, {super.key});
  @override
  Widget build(BuildContext c) {
    final rows = seq(board['history']).take(5).map(obj).toList();
    final wins = rows.where((e) => e['phase'] == 'won').length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading(
          'سجل الفريق',
          rows.isEmpty
              ? 'ستظهر النتيجة بعد أول جولة.'
              : '${rows.length} جولات سابقة  •  $wins مكتملة',
        ),
        for (final e in rows) ...[
          Tile(
            child: Row(
              children: [
                SizedBox(
                  width: 73,
                  height: 75,
                  child: RallyArt(
                    str(e['kind']),
                    percent: units(e['percent']),
                    child: const SizedBox.expand(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${plans[e["kind"]]?.name ?? 'جولة'}  •  ${e["id"]}',
                        style: strong,
                      ),
                      Text(
                        '${phases[e["phase"]] ?? ''}   ${e["percent"]}%  •  ${e["players"]} مساهم',
                        style: soft,
                      ),
                      Text(dateTimeLabel(e['at']), style: soft),
                    ],
                  ),
                ),
              ],
            ),
          ),
          gap,
        ],
        const Text(
          'الفريق يفوز إذا تكتمل الأهداف الثلاثة قبل انتهاء الوقت. أوسمة آخر خمس جولات تبقى داخل السيرفر. اكتب !team باللعبة حتى تشوف أوسمتك.',
          style: soft,
        ),
      ],
    );
  }
}

class _Crew extends StatefulWidget {
  final Store store;
  final RallyRound round;
  final bool fresh;
  final LiveConfig config;
  const _Crew(this.store, this.round, this.fresh, this.config, {super.key});
  @override
  State<_Crew> createState() => _CrewState();
}

class _CrewState extends State<_Crew> {
  bool busy = false;
  String note = '';
  DateTime? last;
  Future<void> share(int i) async {
    if (busy || !widget.fresh) return;
    if (last != null && DateTime.now().difference(last!).inSeconds < 20) {
      toast(context, 'انتظر شوي قبل تغيير دورك');
      return;
    }
    final s = widget.store,
        r = widget.round,
        uid = s.uid,
        text = crewText(r, i);
    if (!await confirmAction(
          context,
          'نشر بالدردشة العامة؟',
          '$text\n\nراح تظهر الرسالة باسمك للجميع. التسجيل باللعبة منفصل.',
        ) ||
        !mounted ||
        busy) {
      return;
    }
    setState(() {
      busy = true;
      note = 'نتأكد من الجولة…';
    });
    const limit = Duration(seconds: 7);
    try {
      if ((await s.connection.timeout(limit).first).snapshot.value != true) {
        throw StateError('اتصل بالإنترنت أولاً');
      }
      final name = str(
        obj((await s.ref('profiles/$uid').get().timeout(limit)).value)['name'],
        '',
      );
      final p = obj((await s.ref('bankPulse').get().timeout(limit)).value),
          b = obj(p['rally']);
      final current = RallyRound.parse(b['round']);
      if (!mounted) return;
      if (name.isEmpty ||
          uid != s.uid ||
          !widget.config.community ||
          widget.config.maintenance) {
        throw StateError('النشر غير متاح حالياً');
      }
      if (!live(p) ||
          b['ready'] != true ||
          current == null ||
          !current.open ||
          current.kind != r.kind ||
          current.id != r.id ||
          current.left(DateTime.now().millisecondsSinceEpoch) <= 0) {
        throw StateError('تغيّرت الجولة. راجع التحديث قبل النشر.');
      }
      last = DateTime.now();
      await s.send(name, text, null).timeout(limit);
      note = 'نشرت رسالتك. التسجيل بشات اللعبة عبر !team join';
    } on StateError catch (e) {
      note = e.message;
    } on TimeoutException {
      note = 'تأخّر الرد. راجع الدردشة قبل تكرار العملية.';
    } catch (e) {
      note = explain(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => Watch(widget.store, 'community', (c, msg) {
    final r = widget.round,
        slots = crewFrom(msg, r, DateTime.now().millisecondsSinceEpoch);
    final own = slots.where((x) => x.uid == widget.store.uid).firstOrNull;
    return Tile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('نسّق دورك', style: strong),
          const Text(
            'اختَر مهمتك حتى يعرفون الشباب شنو راح تتولّى. كل اختيار تنشره يطلع بالدردشة العامة.',
            style: soft,
          ),
          gap,
          for (int i = 0; i < 3; i++)
            Builder(
              builder: (c) {
                final others = slots.where((e) => e.choice == i);
                final mine = own?.choice == i;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    goals[r.plan.tasks[i]]!.name,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    others.isEmpty
                        ? 'ماكو متطوع بعد'
                        : others.map((e) => e.name).join('، '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: soft,
                  ),
                  leading: ItemTextureImage(
                    itemId: goals[r.plan.tasks[i]]!.texture,
                    size: 28,
                  ),
                  trailing: Icon(
                    mine ? Icons.check_circle : Icons.add_circle_outline,
                    color: mine ? crimson : muted,
                  ),
                  onTap: !busy && widget.fresh && !mine ? () => share(i) : null,
                );
              },
            ),
          if (own != null)
            TextButton(
              onPressed: widget.fresh && !busy ? () => share(-1) : null,
              child: const Text('إعلان انسحابي من التنسيق'),
            ),
          if (note.isNotEmpty)
            Text(note, style: const TextStyle(color: crimson)),
          const Divider(),
          const Text(
            'آخر اختيار لكل عضو من أحدث 50 رسالة خلال نصف ساعة. للتسجيل الفعلي استخدم أمر اللعبة حتى ينحسب شغلك.',
            style: soft,
          ),
        ],
      ),
    );
  }, limit: 50);
}
