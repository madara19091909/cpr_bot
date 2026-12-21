import 'journeys.dart';
import 'dart:async';
import 'navigation.dart';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'admin.dart';
import 'data.dart';
import 'design.dart';
import 'events.dart';
import 'kit.dart';
import 'ork.dart';
import 'profile.dart';

Future<String?> pickPicture(int max) async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 960,
    maxHeight: 960,
    imageQuality: 85,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (bytes.length > 4000000) throw Exception('جرّب صورة أصغر');
  for (final width in [432, 320, 240, 192, 144]) {
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: width,
      allowUpscaling: false,
    );
    try {
      final frame = await codec.getNextFrame();
      try {
        final b = await frame.image.toByteData(format: ui.ImageByteFormat.png);
        if (b != null && b.lengthInBytes * 4 / 3 < max) {
          return base64Encode(
            b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes),
          );
        }
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }
  throw Exception('الصورة كبيرة، اختر لقطة أبسط');
}

class Picture extends StatelessWidget {
  final Object? data;
  final Widget fallback;
  const Picture(
    this.data, {
    super.key,
    this.fallback = const ColoredBox(
      color: line,
      child: Center(child: Icon(Icons.broken_image_outlined)),
    ),
  });
  @override
  Widget build(BuildContext c) {
    if (data is! String || (data as String).length > 190000) return fallback;
    try {
      return Image(
        image: ResizeImage(
          MemoryImage(decodeAvatar(data as String)),
          width: 640,
          height: 640,
          policy: ResizeImagePolicy.fit,
        ),
        fit: BoxFit.cover,
        filterQuality: FilterQuality.low,
        errorBuilder: (_, __, ___) => fallback,
      );
    } catch (_) {
      return fallback;
    }
  }
}

void showMember(BuildContext c, Store store, String uid, String name) {
  if (uid.isEmpty) return;
  openPage(c, 'ملف العضو', MemberView(store, uid, name));
}

class DirectoryPage extends StatefulWidget {
  final Store store;
  final bool awards;
  const DirectoryPage(this.store, {super.key, this.awards = false});
  @override
  State<DirectoryPage> createState() => _DirectoryState();
}

class _DirectoryState extends State<DirectoryPage> {
  String term = '';
  @override
  Widget build(BuildContext c) {
    final s = widget.store;
    return Watch(s, 'directory', (c, all) {
      final people =
          all.entries
              .where((e) => normalize(str(e.value)).contains(term))
              .toList()
            ..sort((a, b) => str(a.value).compareTo(str(b.value)));
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText:
                    widget.awards
                        ? 'اختر عضواً لمنحه وساماً'
                        : 'بحث في ${all.length} عضو',
              ),
              onChanged: (v) => setState(() => term = normalize(v)),
            ),
          ),
          if (people.isEmpty) const Text('ماكو نتائج', style: soft),
          Expanded(
            child: ListView.builder(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: people.length,
              itemBuilder: (c, i) {
                final uid = people[i].key, name = str(people[i].value);
                return ListTile(
                  key: ValueKey(uid),
                  leading: MemberAvatar(
                    store: s,
                    uid: uid,
                    name: name,
                    size: 44,
                  ),
                  title: Text(name),
                  subtitle:
                      uid == s.uid ? const Text('أنت', style: soft) : null,
                  trailing: Icon(
                    widget.awards
                        ? Icons.workspace_premium_outlined
                        : Icons.chevron_left_rounded,
                    color: muted,
                  ),
                  onTap: () async {
                    if (!widget.awards) {
                      showMember(c, s, uid, name);
                      return;
                    }
                    final f = await ask(
                      c,
                      'وسام جديد • $name',
                      ['اسم الوسام'],
                      lengths: [52],
                      submit: 'منح الوسام',
                    );
                    if (f != null && c.mounted) {
                      await saveAction(
                        c,
                        () => s.ref('badges/$uid').push().set({
                          'title': f.first,
                          'at': ServerValue.timestamp,
                        }),
                      );
                    }
                  },
                );
              },
            ),
          ),
        ],
      );
    });
  }
}

class MemberCover extends StatelessWidget {
  final String name, bio, player;
  final Widget avatar, cover;
  final VoidCallback? onEdit;
  const MemberCover({
    super.key,
    required this.name,
    required this.bio,
    required this.player,
    required this.avatar,
    required this.cover,
    this.onEdit,
  });
  @override
  Widget build(BuildContext c) => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: ColoredBox(
      color: panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 174,
            child: Stack(
              children: [
                Positioned.fill(bottom: 43, child: cover),
                const Positioned.fill(
                  bottom: 43,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0x99000000)],
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(
                  bottom: 2,
                  start: 16,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: panel,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: avatar,
                    ),
                  ),
                ),
                if (onEdit != null)
                  PositionedDirectional(
                    end: 8,
                    bottom: 0,
                    child: TextButton.icon(
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('تعديل الملف'),
                      style: TextButton.styleFrom(foregroundColor: white),
                      onPressed: onEdit,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(19, 7, 19, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: Theme.of(c).textTheme.titleLarge),
                if (player.isNotEmpty)
                  Row(
                    children: [
                      Icon(Icons.verified_outlined, size: 16, color: accent(c)),
                      const SizedBox(width: 5),
                      Expanded(child: Text(player, style: soft)),
                    ],
                  ),
                if (bio.isNotEmpty) ...[gap, Text(bio)],
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class MemberView extends StatelessWidget {
  final Store s;
  final String uid, name;
  final LiveConfig? config;
  const MemberView(this.s, this.uid, this.name, {super.key, this.config});
  Future<void> edit(BuildContext c, Fields card) async {
    bool shared = card['share'] == true;
    await showModalBottomSheet<void>(
      context: c,
      showDragHandle: true,
      isScrollControlled: true,
      builder:
          (d) => StatefulBuilder(
            builder:
                (d, local) => SafeArea(
                  child: SingleChildScrollView(
                    padding: inset,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AvatarEditor(store: s, name: name),
                        gap,
                        Entry(
                          Icons.notes_rounded,
                          'نبذة عني',
                          detail: str(card['bio'], 'اكتب نبذة قصيرة'),
                          onTap: () async {
                            final v = await ask(
                              d,
                              'النبذة العامة',
                              ['نبذة'],
                              initial: [str(card['bio'], '')],
                              lengths: [150],
                              allowEmpty: true,
                            );
                            if (v != null && d.mounted) {
                              await saveAction(d, () async {
                                await s.ref('cards/$uid').update({
                                  'bio': v.first,
                                  'share': shared,
                                });
                                if (d.mounted) {
                                  local(() => card['bio'] = v.first);
                                }
                              });
                            }
                          },
                        ),
                        Entry(
                          Icons.panorama_outlined,
                          'تغيير الغلاف',
                          detail: 'الغلاف ظاهر للأعضاء',
                          onTap:
                              () => saveAction(d, () async {
                                final pic = await pickPicture(180000);
                                if (pic != null) {
                                  await s.ref('covers/$uid').set(pic);
                                }
                              }, ''),
                        ),
                        TextButton(
                          onPressed:
                              () => saveAction(
                                d,
                                () => s.ref('covers/$uid').remove(),
                              ),
                          child: const Text('إزالة الغلاف'),
                        ),
                        SwitchListTile(
                          value: shared,
                          title: const Text(
                            'إظهار إحصائيات اللعبة وجواز السفر',
                          ),
                          subtitle: const Text(
                            'لأعضاء التطبيق فقط. موقعك ومخزونك ورصيدك تبقى خاصة.',
                            style: soft,
                          ),
                          onChanged:
                              (b) => saveAction(d, () async {
                                await s.ref('cards/$uid').update({
                                  'bio': str(card['bio'], ''),
                                  'share': b,
                                });
                                if (d.mounted) local(() => shared = b);
                              }),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(d),
                          child: const Text('إغلاق'),
                        ),
                      ],
                    ),
                  ),
                ),
          ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final self = uid == s.uid;
    return Watch(
      s,
      'cards/$uid',
      (c, card) => DataView(
        query: s.ref('playerNames/$uid'),
        render: (c, value) {
          final player = str(value, '');
          return ListView(
            key: PageStorageKey('member/$uid'),
            padding: inset,
            children: [
              MemberCover(
                name: name,
                player: player,
                bio: str(card['bio'], ''),
                avatar: MemberAvatar(store: s, uid: uid, name: name, size: 78),
                onEdit: self ? () => edit(c, card) : null,
                cover: DataView(
                  query: s.ref('covers/$uid'),
                  render: (c, v) => Picture(v, fallback: const Skyline()),
                ),
              ),
              gap,
              if (self && player.isEmpty) ...[
                Panel([
                  Entry(
                    Icons.link,
                    'اربط لاعبك بالصراف',
                    detail: 'فعّل المحفظة وإحصائيات اللعبة',
                    onTap: () => pairAccount(c, s),
                  ),
                ]),
                gap,
              ],
              Watch(
                s,
                'badges/$uid',
                (c, list) =>
                    list.isEmpty
                        ? const SizedBox.shrink()
                        : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('أوسمة الإدارة', style: strong),
                            gap,
                            Wrap(
                              spacing: 7,
                              runSpacing: 7,
                              children: [
                                for (final badge in list.values)
                                  Chip(
                                    avatar: const Icon(
                                      Icons.workspace_premium_outlined,
                                      color: crimson,
                                      size: 18,
                                    ),
                                    label: Text(str(obj(badge)['title'])),
                                  ),
                              ],
                            ),
                            gap,
                          ],
                        ),
              ),
              AppRecord(s, uid, key: ValueKey(uid)),
              gap,
              if (player.isNotEmpty)
                if (self || card['share'] == true)
                  Watch(
                    s,
                    'playerStats/$uid',
                    (c, stats) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (self && stats.isNotEmpty) ...[
                          PersonalGoal(s, stats),
                          gap,
                        ],
                        GameRecord(stats),
                      ],
                    ),
                  )
                else
                  const Panel([
                    Entry(Icons.lock_outline, 'إحصائيات اللعبة خاصة'),
                  ]),
              if (self && config != null) ...[
                gap,
                Panel([
                  Entry(
                    Icons.sync,
                    'تحديثات التطبيق',
                    detail: 'Android • $edition\n${config!.status}',
                  ),
                  Entry(
                    Icons.logout,
                    'تسجيل الخروج',
                    onTap: () async {
                      if (await confirmAction(
                        c,
                        'تسجيل الخروج',
                        'تحتاج بيانات الدخول في المرة القادمة.',
                      )) {
                        await s.auth.signOut();
                      }
                    },
                  ),
                ]),
              ],
            ],
          );
        },
      ),
    );
  }
}

class AppRecord extends StatefulWidget {
  final Store s;
  final String uid;
  const AppRecord(this.s, this.uid, {super.key});
  @override
  State<AppRecord> createState() => _AppRecordState();
}

class _AppRecordState extends State<AppRecord> {
  final List<StreamSubscription<int>> _subscriptions = [];
  final _counts = <int, int>{};
  Object? _problem;
  int _generation = 0;
  bool _active = true;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _active = TickerMode.of(context);
  }

  @override
  void initState() {
    super.initState();
    _bind();
  }

  void _bind() {
    final generation = ++_generation;
    _problem = null;
    _counts.clear();
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
    final uid = widget.uid;
    for (final e in ['community', 'gallery', 'winners'].asMap().entries) {
      final q = widget.s.ref(e.value);
      final stream =
          e.key == 2 ? q.onValue : q.orderByChild('uid').equalTo(uid).onValue;
      _subscriptions.add(
        stream
            .map((event) {
              final value = event.snapshot.value;
              if (value is! Map) return 0;
              return e.key == 2
                  ? value.values.where((x) => x == uid).length
                  : value.length;
            })
            .distinct()
            .listen(
              (n) {
                if (mounted && generation == _generation) {
                  _counts[e.key] = n;
                  if (_active) setState(() {});
                }
              },
              onError: (Object err) {
                if (mounted && generation == _generation) {
                  setState(() => _problem = err);
                }
              },
            ),
      );
    }
  }

  @override
  void didUpdateWidget(AppRecord old) {
    super.didUpdateWidget(old);
    if (old.uid != widget.uid || old.s != widget.s) _bind();
  }

  @override
  void dispose() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    super.dispose();
  }

  Query get proposals =>
      widget.s.ref('suggestions').orderByChild('uid').equalTo(widget.uid);
  @override
  Widget build(BuildContext c) {
    if (_problem != null) {
      return Blank(
        icon: Icons.sync_problem_rounded,
        title: 'تعذّر تحميل نشاط المجتمع',
        detail: explain(_problem!),
        action: TextButton(
          onPressed: () => setState(_bind),
          child: const Text('إعادة المحاولة'),
        ),
      );
    }
    if (_counts.length < 3) {
      return const Tile(child: LinearProgressIndicator(minHeight: 3));
    }
    final n = _counts[0]!, photos = _counts[1]!, wins = _counts[2]!;
    return Tile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_graph_rounded, color: crimson, size: 20),
              SizedBox(width: 8),
              Expanded(child: Text('نشاط المجتمع', style: strong)),
            ],
          ),
          gap,
          Metrics({
            'رسالة محفوظة': n,
            'صورة منشورة': photos,
            'فوز بفعالية': wins,
          }),
          const Divider(height: 24),
          Medal('صوت المجتمع', n, 50),
          Medal('عين المصوّر', photos, 3),
          Medal('أول فوز', wins, 1),
          ClubParticipationTile(
            uid: widget.uid,
            children: [
              DataView(
                filterKey: widget.uid,
                query: proposals,
                render: (c, items) {
                  final ideas = obj(items).values.map(obj);
                  final accepted =
                      ideas
                          .where(
                            (r) => [
                              'accepted',
                              'working',
                              'done',
                            ].contains(r['state']),
                          )
                          .length;
                  return Column(
                    children: [
                      Metrics({
                        'أفكار': ideas.length,
                        'معتمدة': accepted,
                        'منفّذة':
                            ideas.where((r) => r['state'] == 'done').length,
                      }),
                      gap,
                      Medal('صاحب فكرة', accepted, 1),
                    ],
                  );
                },
              ),
              for (final path in ['votes', 'attendees'])
                Watch(widget.s, path, (c, rows) {
                  final n =
                      rows.values
                          .where((v) => obj(v).containsKey(widget.uid))
                          .length;
                  return Entry(
                    path == 'votes'
                        ? Icons.how_to_vote_outlined
                        : Icons.event_outlined,
                    path == 'votes' ? 'تصويتات شارك بها' : 'تسجيلات الفعاليات',
                    trailing: Tag('$n'),
                  );
                }),
            ],
          ),
          DataView(
            query: widget.s.ref('joined/${widget.uid}'),
            render:
                (c, j) =>
                    j == null
                        ? const SizedBox.shrink()
                        : Text(
                          'بدء تسجيل النشاط  •  ${dateTimeLabel(j)}',
                          style: soft,
                        ),
          ),
        ],
      ),
    );
  }
}

// The containing profile ListView persists a double scroll offset.
// The expansion state must not use the same PageStorage identifier.
class ClubParticipationTile extends StatelessWidget {
  final String uid;
  final List<Widget> children;

  const ClubParticipationTile({
    super.key,
    required this.uid,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => ExpansionTile(
    key: PageStorageKey<String>('club-participation/$uid'),
    tilePadding: EdgeInsets.zero,
    title: const Text('المشاركة في النادي', style: strong),
    children: children,
  );
}

class Metrics extends StatelessWidget {
  final Map<String, Object?> stats;
  const Metrics(this.stats, {super.key});
  @override
  Widget build(BuildContext c) => LayoutBuilder(
    builder: (c, box) {
      final cols =
          stats.length == 3 && box.maxWidth >= 240
              ? 3
              : box.maxWidth >= 420
              ? 4
              : box.maxWidth >= 240
              ? 3
              : 2;
      return Wrap(
        runSpacing: 14,
        children: [
          for (final x in stats.entries)
            SizedBox(
              width: box.maxWidth / cols,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    str(x.value),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(x.key, textAlign: TextAlign.center, style: soft),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class Medal extends StatelessWidget {
  final String title;
  final int now, goal;
  const Medal(this.title, this.now, this.goal, {super.key});
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: Row(
      children: [
        Icon(
          now >= goal
              ? Icons.workspace_premium_rounded
              : switch (title) {
                'عين المصوّر' => Icons.photo_camera_outlined,
                'صوت المجتمع' => Icons.forum_outlined,
                'صاحب فكرة' => Icons.lightbulb_outline_rounded,
                'أول فوز' => Icons.emoji_events_outlined,
                _ => Icons.shield_outlined,
              },
          color: now >= goal ? accent(c) : muted,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(now >= goal ? 'مكتمل' : '$now من $goal', style: soft),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: (now / goal).clamp(0, 1),
                color: accent(c),
                backgroundColor: line,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class GameRecord extends StatelessWidget {
  final Fields r;
  const GameRecord(this.r, {super.key});
  @override
  Widget build(BuildContext c) {
    final worlds = obj(r['worlds']);
    if (r.isEmpty) {
      return const Panel([
        Entry(
          Icons.timelapse,
          'بانتظار عينة من السيرفر',
          detail: 'تظهر البيانات بعد الدخول والربط.',
        ),
      ]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Tile(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Icon(Icons.sports_esports_outlined, color: crimson, size: 20),
                  SizedBox(width: 8),
                  Expanded(child: Text('داخل السيرفر', style: strong)),
                ],
              ),
              Text(dateTimeLabel(r['at']), style: soft),
              gap,
              Metrics({
                'المستوى': r['level'],
                'الخبرة': r['xp'],
                'دخول': r['joins'],
                'كسر': r['broken'],
                'بناء': r['placed'],
                'مسافة تقريبية': r['distance'],
                'قتل لاعبين': r['kills'],
                'وفيات': r['deaths'],
              }),
              gap,
              Text('وقت اللعب  •  ${durationLabel(r['seconds'])}'),
              const Divider(height: 24),
              if (r['placed'] != null)
                Medal('المعماري', units(r['placed']), 500),
              if (r['broken'] != null)
                Medal('عامل المناجم', units(r['broken']), 1000),
              if (r['distance'] != null)
                Medal('الرحّال', units(r['distance']), 5000),
            ],
          ),
        ),
        gap,
        Tile(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(child: Text('جواز السفر', style: strong)),
                  Tag('${worlds.length} من 3'),
                ],
              ),
              const Text('أول زيارة رصدها الجسر لكل بُعد', style: soft),
              gap,
              for (final id in ['overworld', 'nether', 'the_end'])
                Entry(
                  worlds.containsKey(id)
                      ? Icons.verified_outlined
                      : Icons.lock_outline,
                  dimensionLabel(id),
                  detail:
                      worlds[id] == null
                          ? 'لا يوجد ختم'
                          : dateTimeLabel(worlds[id]),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
