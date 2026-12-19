import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'admin.dart';
import 'data.dart';
import 'design.dart';
import 'events.dart';
import 'observer.dart';

class Dashboard extends StatefulWidget {
  final Store store;
  final int initialPage;
  const Dashboard({super.key, required this.store, this.initialPage = 0});
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  late int page = widget.initialPage;
  late final Timer ticker;
  late final snapshotQuery = widget.store.ref('snapshot');
  @override
  void initState() {
    super.initState();
    ticker = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => DataView(
    query: snapshotQuery,
    render: (c, v) {
      final d = obj(v),
          players =
              seq(d['players']).map(obj).where((p) => p.isNotEmpty).toList();
      final events =
          seq(d['events']).map(PulseEvent.new).toList()
            ..sort((a, b) => b.time.compareTo(a.time));
      final at = d['at'];
      final age = at is num ? DateTime.now().millisecondsSinceEpoch - at : null;
      final fresh = age != null && age >= -60000 && age < 30000;
      final protection = obj(d['protection']);
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final e
                      in [
                        'نظرة عامة',
                        'اللاعبون',
                        'الأحداث',
                        'الرادار',
                        'الحماية',
                      ].asMap().entries)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        label: Text(e.value),
                        selected: page == e.key,
                        onSelected: (_) => setState(() => page = e.key),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              key: PageStorageKey('dashboard-$page'),
              padding: const EdgeInsets.fromLTRB(14, 7, 14, 20),
              children: [
                if (page == 0) ...[
                  const Heading(
                    'مركز العمليات',
                    'MINECRAFT BEDROCK / SERVER MONITOR',
                  ),
                  Tile(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.dns_outlined, color: white),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'BEDROCK SERVER',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: .8,
                                ),
                              ),
                            ),
                            Tag(
                              v == null
                                  ? 'لا بيانات'
                                  : fresh
                                  ? 'بيانات حديثة'
                                  : 'بيانات قديمة',
                              emphasis: !fresh,
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Text(
                          v == null ? '—' : '${players.length}',
                          style: const TextStyle(
                            fontSize: 48,
                            fontWeight: FontWeight.w800,
                            height: 1,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'عدد اللاعبين في آخر لقطة',
                          style: TextStyle(color: muted),
                        ),
                        const Divider(height: 26),
                        Text(
                          'آخر تحديث: ${dateTimeLabel(at)}',
                          style: const TextStyle(color: muted, fontSize: 12),
                        ),
                        if (!fresh)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              'هذه ليست حالة تشغيل مؤكدة. قد يكون السيرفر متوقفاً أو الجسر غير متصل.',
                              style: TextStyle(color: muted, fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _Metric(
                          icon: Icons.history,
                          label: 'أحداث مستلمة',
                          value: '${events.length}',
                          onTap: () => setState(() => page = 2),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: _Metric(
                          icon: Icons.shield_outlined,
                          label: 'قيود PvP',
                          value: '${seq(protection['pvp']).length}',
                          onTap: () => setState(() => page = 4),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => page = 1),
                    icon: const Icon(Icons.person_search_outlined),
                    label: const Text('فتح مركز مراقبة اللاعبين'),
                  ),
                  const SizedBox(height: 17),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'أحدث النشاط',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => page = 2),
                        child: const Text('عرض الكل'),
                      ),
                    ],
                  ),
                  if (events.isEmpty)
                    const Tile(child: Text('لا توجد أحداث واردة حتى الآن.')),
                  for (final e in events.take(4))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: EventCard(
                        key: ValueKey("${e.data['id']}-${e.time}"),
                        event: e,
                      ),
                    ),
                  const SizedBox(height: 12),
                  Reports(store: widget.store),
                ] else if (page == 1)
                  ObserverCenter(
                    store: widget.store,
                    players: players,
                    snapshotFresh: fresh,
                    legacy: PlayerList(
                      players: players,
                      fresh: fresh,
                      store: widget.store,
                    ),
                  )
                else if (page == 2)
                  EventFeed(events: events)
                else if (page == 3)
                  Radar(players: players, fresh: fresh)
                else
                  ProtectionPanel(data: protection, received: v != null),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _Metric extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final VoidCallback onTap;
  const _Metric({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });
  @override
  Widget build(BuildContext c) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(17),
    child: Tile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: muted, size: 21),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
          ),
          Text(label, style: const TextStyle(color: muted, fontSize: 12)),
        ],
      ),
    ),
  );
}

class PlayerList extends StatefulWidget {
  final List<Map<String, dynamic>> players;
  final bool fresh;
  final Store store;
  const PlayerList({
    super.key,
    required this.players,
    required this.fresh,
    required this.store,
  });
  @override
  State<PlayerList> createState() => _PlayerListState();
}

class _PlayerListState extends State<PlayerList> {
  String query = '';
  @override
  Widget build(BuildContext c) {
    final list =
        widget.players
            .where(
              (p) => str(
                p['name'],
              ).toLowerCase().contains(query.toLowerCase().trim()),
            )
            .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading(
          'مركز اللاعبين',
          '${widget.players.length} لاعباً في آخر لقطة${widget.fresh ? '' : ' • بيانات قديمة أو غير متاحة'}',
        ),
        TextField(
          onChanged: (v) => setState(() => query = v),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'البحث باسم اللاعب',
          ),
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          const Blank(
            icon: Icons.group_outlined,
            title: 'لا يوجد لاعب مطابق',
            detail: 'انتظر تحديث السيرفر أو غيّر البحث.',
          ),
        for (final p in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(17),
              onTap:
                  () => Navigator.of(c).push(
                    MaterialPageRoute(
                      builder:
                          (_) => PlayerDetails(
                            store: widget.store,
                            name: str(p['name']),
                          ),
                    ),
                  ),
              child: Tile(
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: ink,
                      foregroundColor: white,
                      child: Text(
                        String.fromCharCode(
                          str(p['name']).runes.first,
                        ).toUpperCase(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            str(p['name']),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            '${dimensionLabel(p['dimension'])} • ${modeLabel(p['mode'])}',
                            style: const TextStyle(color: muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      str(p['health']),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 5),
                    const Icon(Icons.chevron_left, color: muted),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class PlayerDetails extends StatelessWidget {
  final Store store;
  final String name;
  const PlayerDetails({super.key, required this.store, required this.name});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: Text(name)),
    body: DataView(
      query: store.ref('snapshot'),
      render: (c, v) {
        final d = obj(v);
        final list =
            seq(d['players']).map(obj).where((p) => p['name'] == name).toList();
        if (list.isEmpty) {
          return const Blank(
            icon: Icons.person_off_outlined,
            title: 'اللاعب غير موجود في اللقطة',
            detail: 'قد يكون غادر السيرفر. انتظر التحديث التالي.',
          );
        }
        final p = list.first, stats = obj(p['stats']);
        final hp = str(p['health']).split('/');
        final current = hp.length == 2 ? double.tryParse(hp[0]) : null;
        final max = hp.length == 2 ? double.tryParse(hp[1]) : null;
        final fraction =
            current != null &&
                    max != null &&
                    current.isFinite &&
                    max.isFinite &&
                    max > 0
                ? (current / max).clamp(0.0, 1.0).toDouble()
                : null;
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Tile(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Heading(name, 'آخر لقطة: ${dateTimeLabel(d['at'])}'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Tag(modeLabel(p['mode'])),
                      Tag(dimensionLabel(p['dimension'])),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'الصحة  ${str(p['health'])}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (fraction != null) ...[
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: fraction,
                      minHeight: 7,
                      borderRadius: BorderRadius.circular(10),
                      backgroundColor: line,
                    ),
                  ],
                  const Divider(height: 30),
                  const Text('الإحداثيات', style: TextStyle(color: muted)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final axis in ['x', 'y', 'z'])
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                axis.toUpperCase(),
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                str(p[axis]),
                                textDirection: TextDirection.ltr,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Tile(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Heading('الإحصائيات', 'البيانات المحفوظة داخل المود'),
                  _Detail('مدة اللعب', durationLabel(stats['playtimeSec'])),
                  _Detail('الوفيات', str(stats['deaths'])),
                  _Detail('مرات الدخول', str(stats['joins'])),
                  _Detail('آخر دخول', dateTimeLabel(stats['lastJoin'])),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _TextItems(
              title: 'المعدات',
              icon: Icons.checkroom_outlined,
              value: p['equipment'],
            ),
            const SizedBox(height: 12),
            _TextItems(
              title: 'المخزون',
              icon: Icons.inventory_2_outlined,
              value: p['inventory'],
            ),
            const SizedBox(height: 12),
            Tile(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Heading('سجل اللاعب', 'آخر الأحداث المتوفرة من المود'),
                  if (seq(p['timeline']).isEmpty)
                    const Text('لا توجد أحداث مسجلة.'),
                  for (final t in seq(p['timeline']).reversed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.history, color: muted),
                      title: Text(
                        str(obj(t)['text']).replaceAll(RegExp(r'<[^>]*>'), ''),
                      ),
                      subtitle: Text(
                        dateTimeLabel(obj(t)['t']),
                        style: const TextStyle(color: muted, fontSize: 11),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _Detail extends StatelessWidget {
  final String label, value;
  const _Detail(this.label, this.value);
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: const TextStyle(color: muted))),
        Expanded(child: Text(value, textAlign: TextAlign.end)),
      ],
    ),
  );
}

class _TextItems extends StatelessWidget {
  final String title;
  final IconData icon;
  final Object? value;
  const _TextItems({
    required this.title,
    required this.icon,
    required this.value,
  });
  @override
  Widget build(BuildContext c) {
    final lines =
        str(value, '')
            .split('\n')
            .map((s) => s.trim().replaceAll(RegExp(r'<[^>]*>'), ''))
            .where((s) => s.isNotEmpty)
            .toList();
    return Tile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Heading(title, 'بيانات العناصر الواردة من المود'),
          if (lines.isEmpty) const Text('لا توجد بيانات متاحة'),
          for (final s in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Icon(icon, size: 17, color: muted),
                  const SizedBox(width: 8),
                  Expanded(child: Text(s)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class ProtectionPanel extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool received;
  const ProtectionPanel({
    super.key,
    required this.data,
    required this.received,
  });
  @override
  Widget build(BuildContext c) {
    final pvp = seq(data['pvp']),
        items = obj(data['items']),
        global = obj(items['global']),
        personal = obj(items['players']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('مركز الحماية', 'القيود الموجودة في آخر لقطة من السيرفر'),
        if (!received || data.isEmpty)
          const Tile(child: Text('لم تصل بيانات الحماية بعد.')),
        if (received && data.isNotEmpty) ...[
          Tile(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Heading('حظر PvP', '${pvp.length} لاعباً'),
                if (pvp.isEmpty) const Text('لا توجد قيود مرسلة'),
                for (final n in pvp)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.shield_outlined),
                    title: Text(str(n)),
                    trailing: const Tag('مقيد'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Tile(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Heading('حدود العناصر', 'القيود العامة والخاصة'),
                if (global.isEmpty && personal.isEmpty)
                  const Text('لا توجد حدود مرسلة'),
                for (final e in global.entries) _Detail(e.key, str(e.value)),
                for (final e in personal.entries) ...[
                  const Divider(),
                  Text(
                    e.key,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  for (final n in obj(e.value).entries)
                    _Detail(n.key, str(n.value)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'لتعديل القيود استخدم تبويب التحكم.',
            style: TextStyle(color: muted),
          ),
        ],
      ],
    );
  }
}

class Radar extends StatefulWidget {
  final List<Map<String, dynamic>> players;
  final bool fresh;
  const Radar({super.key, required this.players, required this.fresh});
  @override
  State<Radar> createState() => _RadarState();
}

class _RadarState extends State<Radar> {
  String world = '';
  @override
  Widget build(BuildContext c) {
    final dims =
        widget.players.map((p) => str(p['dimension'])).toSet().toList()..sort();
    final selected =
        dims.contains(world) ? world : (dims.isEmpty ? '' : dims.first);
    final ps =
        widget.players
            .where(
              (p) =>
                  str(p['dimension']) == selected &&
                  p['x'] is num &&
                  p['z'] is num,
            )
            .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading(
          'رادار المواقع',
          'مخطط X / Z نسبي للاعبين • ليس خريطة تضاريس',
        ),
        if (!widget.fresh)
          const Text(
            'بيانات قديمة أو غير متاحة',
            style: TextStyle(color: muted),
          ),
        Wrap(
          spacing: 6,
          children: [
            for (final d in dims)
              ChoiceChip(
                label: Text(dimensionLabel(d)),
                selected: selected == d,
                onSelected: (_) => setState(() => world = d),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Tile(
          child:
              ps.isEmpty
                  ? const Blank(
                    icon: Icons.location_off_outlined,
                    title: 'لا توجد إحداثيات',
                    detail: 'ستظهر النقاط عند وصول بيانات اللاعبين.',
                  )
                  : Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: InteractiveViewer(
                          minScale: 1,
                          maxScale: 4,
                          child: SizedBox(
                            height: 220,
                            width: double.infinity,
                            child: CustomPaint(
                              painter: _RadarPainter(ps, accent(c)),
                              size: Size.infinite,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'شمال −Z • شرق +X',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(color: muted, fontSize: 11),
                      ),
                      for (final e in ps.asMap().entries)
                        _Detail(
                          '${e.key + 1}. ${str(e.value['name'])}',
                          'X ${str(e.value['x'])} / Z ${str(e.value['z'])}',
                        ),
                    ],
                  ),
        ),
      ],
    );
  }
}

class _RadarPainter extends CustomPainter {
  final List<Map<String, dynamic>> players;
  final Color color;
  _RadarPainter(this.players, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final xs = players.map((p) => (p['x'] as num).toDouble()).toList(),
        zs = players.map((p) => (p['z'] as num).toDouble()).toList();
    final minX = xs.reduce(math.min),
        maxX = xs.reduce(math.max),
        minZ = zs.reduce(math.min),
        maxZ = zs.reduce(math.max);
    final span = math.max(1.0, math.max(maxX - minX, maxZ - minZ));
    final scale = math.max(1.0, math.min(size.width, size.height) - 48) / span;
    final grid =
        Paint()
          ..color = line
          ..strokeWidth = 1;
    for (int i = 0; i <= 8; i++) {
      final x = size.width * i / 8, y = size.height * i / 8;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    for (int i = 0; i < players.length; i++) {
      final p = Offset(
        size.width / 2 + (xs[i] - (minX + maxX) / 2) * scale,
        size.height / 2 + (zs[i] - (minZ + maxZ) / 2) * scale,
      );
      canvas.drawCircle(p, 10, Paint()..color = color);
      final label = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: const TextStyle(
            color: ink,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, p - Offset(label.width / 2, label.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => true;
}
