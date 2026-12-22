import 'rally.dart';
import 'pocket.dart';
import 'world_art.dart';
import 'journeys.dart';
import 'world_view.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'admin.dart';
import 'data.dart';
import 'design.dart';
import 'events.dart';
import 'kit.dart';
import 'member.dart';
import 'ork.dart';
import 'atlas.dart';
import 'phone.dart';

part 'hub.dart';

const labels = {
  'gallery': 'معرض المجتمع',
  'galleryReview': 'مراجعة المعرض',
  'events': 'الفعاليات والجوائز',
  'polls': 'التصويت',
  'suggestions': 'اقتراحات الأعضاء',
};
const states = {
  'pending': 'بانتظار المراجعة',
  'accepted': 'مقبول',
  'working': 'قيد التنفيذ',
  'done': 'تم التنفيذ',
  'rejected': 'مرفوض',
};

class ClubPage extends StatelessWidget {
  final Store s;
  final LiveConfig? config;
  const ClubPage(this.s, {super.key, this.config});
  @override
  Widget build(BuildContext c) {
    void open(String k) => openPage(c, labels[k]!, Feed(s, k));
    return ClubHome(
      status: BridgeStatus(s, config: config),
      onOpen: (k) {
        switch (k) {
          case 'hub':
            openPage(c, 'مركزي', PersonalHub(s));
            return;
          case 'saved':
            openPage(c, 'الرسائل المحفوظة', SavedMessages(s));
            return;
          case 'members':
            openPage(c, 'دليل الأعضاء', DirectoryPage(s));
            return;
          case 'atlas':
            openPage(c, 'أطلس العالم', Atlas(s));
            return;
          case 'sounds':
            openPage(c, 'مكتبة الأصوات', Sounds(s));
            return;
          case 'activity':
            openPage(c, 'أوقات النشاط', Activity(s));
            return;
          case 'phone':
            openPage(c, 'تفضيلات أندرويد', const PhonePrefs());
            return;
          default:
            open(k);
        }
      },
    );
  }
}

class ClubHome extends StatelessWidget {
  final Widget status;
  final ValueChanged<String> onOpen;
  const ClubHome({super.key, required this.status, required this.onOpen});
  static const entries = [
    ('members', 'الأعضاء', Icons.people_outline_rounded),
    ('gallery', 'المعرض', Icons.photo_library_outlined),
    ('events', 'الفعاليات', Icons.emoji_events_outlined),
    ('atlas', 'الخريطة', Icons.map_outlined),
    ('polls', 'التصويت', Icons.how_to_vote_outlined),
    ('suggestions', 'المقترحات', Icons.lightbulb_outline_rounded),
  ];
  @override
  Widget build(BuildContext c) => ListView(
    key: const PageStorageKey('club/home'),
    padding: inset,
    children: [
      status,
      const SizedBox(height: 8),
      Row(
        children: [
          const Expanded(child: Text('المجتمع', style: strong)),
          TextButton.icon(
            onPressed: () => onOpen('hub'),
            icon: const Icon(Icons.space_dashboard_outlined, size: 18),
            label: const Text('مركزي'),
          ),
        ],
      ),
      const SizedBox(height: 4),
      LayoutBuilder(
        builder: (c, box) {
          final scale = MediaQuery.textScalerOf(c).scale(13) / 13;
          final cols =
              box.maxWidth / scale < 280
                  ? 2
                  : box.maxWidth >= 630
                  ? 6
                  : 3;
          return Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              for (final e in entries)
                SizedBox(
                  width: (box.maxWidth - 9 * (cols - 1)) / cols,
                  child: Material(
                    color: panel,
                    shape: const RoundedRectangleBorder(
                      borderRadius: radius,
                      side: BorderSide(color: line, width: .8),
                    ),
                    child: InkWell(
                      onTap: () => onOpen(e.$1),
                      borderRadius: radius,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 14,
                        ),
                        child: Column(
                          children: [
                            Icon(e.$3, size: 25, color: accent(c)),
                            const SizedBox(height: 8),
                            Text(
                              e.$2,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 21),
      const Text('أدوات النادي', style: strong),
      gap,
      Panel([
        Entry(
          Icons.bookmarks_outlined,
          'الرسائل المحفوظة',
          detail: 'من الدردشة العامة • على هذا الجهاز',
          onTap: () => onOpen('saved'),
        ),
        Entry(
          Icons.insights_outlined,
          'أوقات النشاط',
          detail: 'توزيع اللاعبين خلال آخر 24 ساعة',
          onTap: () => onOpen('activity'),
        ),
        Entry(
          Icons.graphic_eq_rounded,
          'مكتبة الأصوات',
          detail: 'جرّب الأصوات على حسابك المرتبط',
          onTap: () => onOpen('sounds'),
        ),
        Entry(
          Icons.notifications_none_rounded,
          'الإشعارات والويدجت',
          onTap: () => onOpen('phone'),
        ),
      ]),
    ],
  );
}

class BridgeStatus extends StatefulWidget {
  final Store s;
  final LiveConfig? config;
  const BridgeStatus(this.s, {super.key, this.config});
  @override
  State<BridgeStatus> createState() => _Status();
}

class _Status extends State<BridgeStatus> {
  String selected = "overworld";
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
    final board = obj(p['worlds']);
    final fresh = live(p) && board['api'] == 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BridgeCard(p),
        RallyLink(widget.s, p, config: widget.config),
        const SizedBox(height: 6),
        Row(
          children: [
            const Expanded(child: Text('العوالم', style: strong)),
            TextButton.icon(
              icon: const Icon(Icons.backpack_outlined, size: 19),
              label: const Text('دفتر الرحلات'),
              onPressed:
                  () => openPage(
                    c,
                    'دفتر الرحلات',
                    Journeys(widget.s, initial: selected),
                  ),
            ),
          ],
        ),
        if (board["api"] == 1)
          WorldDeck(
            board,
            selected,
            (dim) => setState(() => selected = dim),
            fresh: fresh,
          ),
        gap,
        TravelNotice(selected, board, fresh),
      ],
    );
  });
}

class BridgeCard extends StatelessWidget {
  final Fields pulse;
  const BridgeCard(this.pulse, {super.key});
  @override
  Widget build(BuildContext c) {
    final ok = live(pulse);
    return Tile(
      child: Row(
        children: [
          Icon(
            ok ? Icons.sensors_rounded : Icons.sensors_off_outlined,
            color: ok ? accent(c) : muted,
            size: 24,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ok ? 'الجسر متصل' : 'بانتظار الجسر', style: strong),
                Text(
                  pulse['at'] == null
                      ? 'ما وصلت بيانات بعد'
                      : ok
                      ? 'آخر مزامنة  •  ${clock(pulse['at'])}'
                      : 'آخر مزامنة  •  ${dateTimeLabel(pulse['at'])}',
                  style: soft,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            children: [
              Text(
                ok ? str(pulse['online']) : '—',
                style: const TextStyle(
                  fontFamily: 'DamarLatin',
                  fontSize: 23,
                  height: 1.1,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Text('لاعب متصل', style: soft),
            ],
          ),
        ],
      ),
    );
  }
}

class Feed extends StatefulWidget {
  final Store s;
  final String kind;
  final bool admin;
  final String? focusId;
  const Feed(this.s, this.kind, {super.key, this.admin = false, this.focusId});
  @override
  State<Feed> createState() => _FeedState();
}

class _FeedState extends State<Feed> {
  Store get s => widget.s;
  String get k => widget.kind;
  bool get admin => widget.admin;
  int limit = 20;
  late final Timer tick;
  @override
  void initState() {
    super.initState();
    tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted &&
          TickerMode.of(context) &&
          (k == 'polls' || k == 'events')) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    tick.cancel();
    super.dispose();
  }

  Future<void> add() async {
    final pic = k == 'gallery', idea = k == 'suggestions', poll = k == 'polls';
    final f = await ask(
      context,
      pic
          ? 'لقطة جديدة'
          : idea
          ? 'اقتراح جديد'
          : poll
          ? 'تصويت جديد'
          : 'فعالية جديدة',
      pic || idea
          ? [pic ? 'وصف الصورة' : 'فكرتك']
          : [
            'العنوان',
            if (poll) ...['الخيار الأول', 'الخيار الثاني'],
            'المدة بالدقائق',
          ],
      numeric: pic || idea ? {} : {poll ? 3 : 1},
      lengths:
          pic || idea
              ? [pic ? 110 : 250]
              : [
                120,
                if (poll) ...[60, 60],
                6,
              ],
      note:
          pic
              ? 'تنشر الصورة بعد مراجعتها. انتبه للإحداثيات وبياناتك الشخصية.'
              : null,
      submit: pic ? 'اختيار لقطة' : 'نشر',
    );
    if (f == null || !mounted) return;
    await saveAction(context, () async {
      final record = <String, dynamic>{'at': ServerValue.timestamp};
      if (pic || idea) {
        record.addAll({'uid': s.uid, 'text': f.first});
        if (pic) {
          final image = await pickPicture(190000);
          if (image == null || !mounted) return;
          if (!await confirmAction(
            context,
            'إرسال الصورة للمراجعة؟',
            'يطلع عليها فريق الإدارة قبل نشرها للأعضاء.',
          )) {
            return;
          }
          record['image'] = image;
        } else {
          record['state'] = 'pending';
        }
      } else {
        final minutes = whole(f.last);
        if (minutes < 1 || minutes > 43200) {
          throw Exception('مدة النشر من دقيقة إلى 30 يوماً');
        }
        record.addAll({
          'title': f.first,
          'until': DateTime.now().millisecondsSinceEpoch + 60000 * minutes,
          if (poll) ...{'left': f[1], 'right': f[2]},
        });
      }
      await s.ref(pic ? 'galleryReview' : k).push().set(record);
      if (mounted) toast(context, pic ? 'وصلت اللقطة للإدارة' : 'تم النشر');
    }, '');
  }

  Widget item(String id, Fields r, Fields names) {
    final uid = str(r['uid'], ''),
        name = str(names[uid], 'عضو'),
        review = k == 'galleryReview',
        closed = units(r['until']) <= DateTime.now().millisecondsSinceEpoch;
    final title = str(r['title'], str(r['text']));
    return Padding(
      key: ValueKey(id),
      padding: const EdgeInsets.only(bottom: 12),
      child: Tile(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (uid.isNotEmpty)
              InkWell(
                onTap: () => showMember(context, s, uid, name),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Text(
                    name,
                    style: const TextStyle(
                      color: crimson,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            if (review || k == 'gallery') ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 1.6,
                  child:
                      review
                          ? Picture(r['image'])
                          : DataView(
                            query: s.ref('photos/$id'),
                            render: (c, v) => Picture(v),
                          ),
                ),
              ),
              gap,
            ],
            Text(title, style: strong),
            const SizedBox(height: 5),
            Text(
              r['until'] == null
                  ? dateTimeLabel(r['at'])
                  : '${closed ? 'انتهى' : 'يغلق'}  •  ${dateTimeLabel(r['until'])}',
              style: soft,
            ),
            if (k == 'suggestions') ...[
              gap,
              Row(
                children: [
                  Expanded(
                    child: Text(
                      states[r['state']] ?? '',
                      style: const TextStyle(color: crimson),
                    ),
                  ),
                  if (admin)
                    PopupMenuButton<String>(
                      onSelected:
                          (v) => saveAction(
                            context,
                            () =>
                                v == 'delete'
                                    ? s.ref('$k/$id').remove()
                                    : s.ref('$k/$id/state').set(v),
                          ),
                      itemBuilder:
                          (_) => [
                            for (final x in states.entries)
                              PopupMenuItem(value: x.key, child: Text(x.value)),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('حذف'),
                            ),
                          ],
                    ),
                ],
              ),
            ],
            if (k == 'gallery')
              Watch(
                s,
                'likes/$id',
                (c, likes) => Row(
                  children: [
                    TextButton.icon(
                      onPressed:
                          () => saveAction(
                            c,
                            () => s
                                .ref('likes/$id/${s.uid}')
                                .set(likes.containsKey(s.uid) ? null : true),
                            '',
                          ),
                      icon: Icon(
                        likes.containsKey(s.uid)
                            ? Icons.favorite
                            : Icons.favorite_border,
                      ),
                      label: Text('${likes.length}'),
                    ),
                    if (admin)
                      TextButton(
                        onPressed: () async {
                          if (await confirmAction(
                                c,
                                'حذف الصورة؟',
                                'ستختفي من معرض المجتمع',
                              ) &&
                              c.mounted) {
                            await saveAction(
                              c,
                              () => s.root.update({
                                'gallery/$id': null,
                                'photos/$id': null,
                                'likes/$id': null,
                              }),
                            );
                          }
                        },
                        child: const Text('حذف'),
                      ),
                  ],
                ),
              ),
            if (review && admin)
              Wrap(
                spacing: 12,
                children: [
                  for (final accept in [true, false])
                    TextButton(
                      onPressed:
                          () => saveAction(
                            context,
                            () => s.root.update({
                              'galleryReview/$id': null,
                              if (accept) ...{
                                'photos/$id': r['image'],
                                'gallery/$id': {
                                  'uid': uid,
                                  'text': title,
                                  'at': ServerValue.timestamp,
                                },
                              },
                            }),
                          ),
                      child: Text(accept ? 'اعتماد ونشر' : 'رفض'),
                    ),
                ],
              ),
            if (k == 'polls')
              Watch(
                s,
                'votes/$id',
                (c, v) => Column(
                  children: [
                    for (final key in ['left', 'right']) ...[
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(str(r[key])),
                        trailing: Text(
                          '${v.values.where((x) => x == key).length} صوت',
                        ),
                        leading: Icon(
                          v[s.uid] == key
                              ? Icons.check_circle
                              : Icons.circle_outlined,
                          color: v[s.uid] == key ? crimson : muted,
                        ),
                        onTap:
                            closed || v.containsKey(s.uid)
                                ? null
                                : () async {
                                  if (await confirmAction(
                                        c,
                                        'تثبيت صوتك؟',
                                        str(r[key]),
                                      ) &&
                                      c.mounted) {
                                    await saveAction(
                                      c,
                                      () =>
                                          s.ref('votes/$id/${s.uid}').set(key),
                                    );
                                  }
                                },
                      ),
                      LinearProgressIndicator(
                        value:
                            v.isEmpty
                                ? 0
                                : v.values.where((x) => x == key).length /
                                    v.length,
                        color: crimson,
                        backgroundColor: line,
                      ),
                    ],
                    gap,
                    Text('${v.length} مشاركة • التصويت علني', style: soft),
                  ],
                ),
              ),
            if (k == 'events')
              Watch(
                s,
                'attendees/$id',
                (c, users) => DataView(
                  query: s.ref('winners/$id'),
                  render:
                      (c, winner) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          gap,
                          Text('${users.length} مشارك', style: soft),
                          if (!closed)
                            OutlinedButton(
                              onPressed:
                                  () => saveAction(
                                    c,
                                    () => s
                                        .ref('attendees/$id/${s.uid}')
                                        .set(
                                          users.containsKey(s.uid)
                                              ? null
                                              : true,
                                        ),
                                  ),
                              child: Text(
                                users.containsKey(s.uid)
                                    ? 'إلغاء التسجيل'
                                    : 'أشارك بالفعالية',
                              ),
                            ),
                          if (winner != null)
                            Entry(
                              Icons.emoji_events_outlined,
                              'الفائز • ${str(names[winner])}',
                            ),
                          if (admin &&
                              closed &&
                              winner == null &&
                              users.isNotEmpty)
                            PopupMenuButton<String>(
                              onSelected:
                                  (u) => saveAction(
                                    c,
                                    () => s.ref('winners/$id').set(u),
                                  ),
                              itemBuilder:
                                  (_) => [
                                    for (final u in users.keys)
                                      PopupMenuItem(
                                        value: u,
                                        child: Text(str(names[u], u)),
                                      ),
                                  ],
                              child: const Padding(
                                padding: EdgeInsets.all(12),
                                child: Text(
                                  'اختيار الفائز',
                                  style: TextStyle(color: crimson),
                                ),
                              ),
                            ),
                        ],
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final canAdd =
        admin
            ? k == 'polls' || k == 'events'
            : k == 'suggestions' || k == 'gallery';
    return Watch(
      s,
      'directory',
      (c, names) => Watch(s, k, (c, list) {
        final rows = newest(list);
        final focus = widget.focusId;
        if (focus != null) {
          final index = rows.indexWhere((row) => row.key == focus);
          if (index > 0) rows.insert(0, rows.removeAt(index));
          if (index < 0) {
            return const Blank(
              icon: Icons.history,
              title: 'المشاركة غير متاحة',
              detail:
                  'أُزيلت أو صارت خارج أحدث النتائج. افتح القسم من النادي لمراجعة الأقدم.',
            );
          }
        }
        return ListView.builder(
          padding: inset,
          itemCount: rows.length + 2,
          itemBuilder: (c, i) {
            if (i == 0) {
              return canAdd
                  ? Padding(
                    padding: const EdgeInsets.only(bottom: 15),
                    child: FilledButton.icon(
                      onPressed: add,
                      icon: const Icon(Icons.add),
                      label: Text(
                        {
                          'events': 'إنشاء فعالية',
                          'gallery': 'إرسال لقطة',
                          'polls': 'تصويت جديد',
                          'suggestions': 'اقتراح جديد',
                        }[k]!,
                      ),
                    ),
                  )
                  : const SizedBox.shrink();
            }
            if (i > rows.length) {
              return rows.isEmpty
                  ? const Blank(
                    icon: Icons.inbox_outlined,
                    title: 'لا توجد مشاركات بعد',
                    detail: 'ستظهر المشاركات الجديدة هنا.',
                  )
                  : rows.length < limit
                  ? const SizedBox.shrink()
                  : TextButton(
                    onPressed: () => setState(() => limit += 20),
                    child: const Text('عرض المزيد'),
                  );
            }
            final e = rows[i - 1];
            return KeyedSubtree(
              key: ValueKey(e.key),
              child: item(e.key, obj(e.value), names),
            );
          },
        );
      }, limit: limit),
    );
  }
}

const sounds = {
  'random.levelup': 'رفع المستوى',
  'random.orb': 'جمع الخبرة',
  'random.pop': 'التقاط غرض',
  'note.pling': 'نغمة قصيرة',
  'note.harp': 'قيثارة',
  'note.bass': 'نغمة عميقة',
  'random.chestopen': 'فتح الصندوق',
  'random.anvil_use': 'السندان',
};

class Sounds extends StatelessWidget {
  final Store s;
  const Sounds(this.s, {super.key});
  @override
  Widget build(BuildContext c) => Watch(
    s,
    'playerNames',
    (c, players) => Watch(
      s,
      'sounds/${s.uid}',
      (c, queue) => ListView(
        padding: inset,
        children: [
          Heading(
            'أصوات اللعبة',
            players[s.uid] == null
                ? 'اربط حساب اللعبة أولاً'
                : queue.isEmpty
                ? 'ادخل للسيرفر وجرّب الصوت على لاعبك فقط.'
                : 'بانتظار الجسر',
          ),
          Watch(
            s,
            'soundResult/${s.uid}',
            (c, x) =>
                x.isEmpty
                    ? const SizedBox.shrink()
                    : Text(
                      '${clock(x['at'])}  •  ${{'offline': 'اللاعب غير متصل', 'expired': 'انتهت صلاحية الطلب', 'played': 'نفّذ الجسر طلب التشغيل', 'failed': 'تعذر تشغيل الصوت'}[x['status']] ?? '—'}',
                      style: soft,
                    ),
          ),
          for (final e in sounds.entries)
            Entry(
              Icons.volume_up_outlined,
              e.value,
              detail: e.key,
              onTap:
                  players[s.uid] == null || queue.isNotEmpty
                      ? null
                      : () => saveAction(
                        c,
                        () => s.ref('sounds/${s.uid}').set({
                          'id': e.key,
                          'at': ServerValue.timestamp,
                        }),
                        'أُرسل طلب التشغيل',
                      ),
            ),
        ],
      ),
    ),
  );
}

class CommandBuilder extends StatefulWidget {
  final Store s;
  const CommandBuilder(this.s, {super.key});
  @override
  State<CommandBuilder> createState() => _CmdState();
}

class _CmdState extends State<CommandBuilder> {
  final actions = {
    'time set': {'day': 'نهار', 'night': 'ليل', 'noon': 'ظهيرة'},
    'weather': {'clear': 'صحو', 'rain': 'مطر', 'thunder': 'عاصفة'},
    'playsound': sounds,
  };
  String kind = 'time set', value = 'day';
  @override
  Widget build(BuildContext c) {
    final command = '$kind $value${kind == 'playsound' ? ' @a' : ''}';
    return ListView(
      padding: inset,
      children: [
        const Heading(
          'معاينة الأمر',
          'اختر الإجراء والقيمة وراجع الأمر قبل إرساله للجسر.',
        ),
        Wrap(
          spacing: 7,
          children: [
            for (final e
                in {
                  'time set': 'الوقت',
                  'weather': 'الطقس',
                  'playsound': 'صوت للجميع',
                }.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: kind == e.key,
                onSelected:
                    (_) => setState(() {
                      kind = e.key;
                      value = actions[kind]!.keys.first;
                    }),
              ),
          ],
        ),
        gap,
        Panel([
          for (final e in actions[kind]!.entries)
            ListTile(
              title: Text(e.value),
              trailing:
                  e.key == value
                      ? const Icon(Icons.check, color: crimson)
                      : null,
              onTap: () => setState(() => value = e.key),
            ),
        ]),
        gap,
        Tile(
          child: SelectableText(
            '/$command',
            textDirection: TextDirection.ltr,
            style: strong,
          ),
        ),
        gap,
        FilledButton(
          onPressed: () async {
            if (await confirmAction(c, 'إرسال الأمر للسيرفر؟', command) &&
                c.mounted) {
              await saveAction(
                c,
                () => widget.s.job('command', command),
                'راجع نتيجة التنفيذ في لوحة التحكم',
              );
            }
          },
          child: const Text('إرسال الأمر'),
        ),
      ],
    );
  }
}

class Activity extends StatelessWidget {
  final Store s;
  const Activity(this.s, {super.key});
  @override
  Widget build(BuildContext c) => Watch(s, 'activity', (c, rows) {
    final now = DateTime.now(),
        hours = List.generate(
          24,
          (i) => DateTime(now.year, now.month, now.day, now.hour - i),
        );
    final peaks = <int, int>{};
    for (final raw in rows.values) {
      final r = obj(raw),
          t = DateTime.fromMillisecondsSinceEpoch(units(r['at']));
      final h = DateTime(t.year, t.month, t.day, t.hour).millisecondsSinceEpoch;
      final n = units(r['count']);
      if (n > (peaks[h] ?? -1)) peaks[h] = n;
    }
    final data = hours.map((h) => peaks[h.millisecondsSinceEpoch]).toList();
    final high = data.whereType<int>().fold<int>(0, (a, b) => a > b ? a : b);
    return ListView(
      padding: inset,
      children: [
        Heading(
          'أعلى حضور مسجّل  •  $high',
          'أعلى عدد مرصود كل ساعة بتوقيت جهازك. الفراغ يعني ماكو عينة.',
        ),
        for (final pair in data.asMap().entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 60,
                  child: Text(
                    clock(hours[pair.key].millisecondsSinceEpoch),
                    style: soft,
                  ),
                ),
                Expanded(
                  child: LinearProgressIndicator(
                    minHeight: 9,
                    borderRadius: BorderRadius.circular(6),
                    value: high == 0 ? 0 : (pair.value ?? 0) / high,
                    color: crimson,
                    backgroundColor:
                        pair.value == null ? Colors.transparent : line,
                  ),
                ),
                SizedBox(
                  width: 34,
                  child: Text(str(pair.value), textAlign: TextAlign.end),
                ),
              ],
            ),
          ),
      ],
    );
  }, limit: 288);
}
