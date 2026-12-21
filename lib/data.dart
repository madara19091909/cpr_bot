import 'navigation.dart';
import 'package:flutter/material.dart';
import 'data.dart';
import 'design.dart';

String dateTimeLabel(Object? value) {
  if (value is! num || !value.isFinite || value.abs() > 8640000000000000) {
    return 'وقت غير متاح';
  }
  final t = DateTime.fromMillisecondsSinceEpoch(value.toInt()).toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}/${two(t.month)}/${two(t.day)}  ${two(t.hour)}:${two(t.minute)}';
}

String durationLabel(Object? value) {
  if (value is! num || !value.isFinite || value < 0) return 'غير متاح';
  final n = value.toInt();
  return '${n ~/ 3600} س  ${(n % 3600) ~/ 60} د  ${n % 60} ث';
}

String dimensionLabel(Object? v) {
  switch (str(v).replaceFirst('minecraft:', '')) {
    case 'overworld':
      return 'العالم الرئيسي';
    case 'nether':
      return 'النذر';
    case 'the_end':
      return 'الإند';
    default:
      return str(v);
  }
}

String modeLabel(Object? v) {
  switch (str(v).toLowerCase()) {
    case 'survival':
      return 'نجاة';
    case 'creative':
      return 'إبداعي';
    case 'adventure':
      return 'مغامرة';
    case 'spectator':
      return 'متفرج';
    default:
      return str(v);
  }
}

class PulseEvent {
  final Map<String, dynamic> data;
  PulseEvent(Object? v) : data = obj(v);
  String get type => str(data['type'], 'unknown');
  String get player => str(data['p'], 'السيرفر');
  int get time => data['t'] is num ? (data['t'] as num).toInt() : 0;
  Map<String, dynamic> get details => obj(data['d']);
  int get severity => data['s'] is num ? (data['s'] as num).toInt() : 0;
  String get category => switch (type) {
    'join' || 'leave' || 'death' || 'gm' || 'dim' => 'players',
    'eq' || 'inv' => 'items',
    'lim' || 'pvpb' => 'protection',
    'srv' => 'server',
    _ => 'other',
  };
  String get title => switch (type) {
    'srv' =>
      details['kind'] == 'start'
          ? 'تشغيل السيرفر'
          : details['kind'] == 'stop'
          ? 'إيقاف السيرفر'
          : 'حدث في السيرفر',
    'join' => 'دخول لاعب',
    'leave' => 'مغادرة لاعب',
    'death' => 'وفاة في اللعبة',
    'dim' => 'انتقال بين العوالم',
    'gm' => 'تغيير نمط اللعب',
    'inv' => 'تغيير المخزون',
    'eq' => 'تغيير المعدات',
    'lim' => 'حدث حد العناصر',
    'pvpb' => 'حدث قيد PvP',
    _ => 'حدث غير مصنف',
  };
  IconData get icon => switch (type) {
    'srv' => Icons.power_settings_new,
    'join' => Icons.login,
    'leave' => Icons.logout,
    'death' => Icons.person_off_outlined,
    'dim' => Icons.public,
    'gm' => Icons.sports_esports_outlined,
    'inv' => Icons.inventory_2_outlined,
    'eq' => Icons.checkroom_outlined,
    'lim' || 'pvpb' => Icons.shield_outlined,
    _ => Icons.bolt,
  };
  List<MapEntry<String, String>> get rows {
    final d = details;
    final out = <MapEntry<String, String>>[];
    void add(String label, Object? value) {
      if (value != null && value.toString().isNotEmpty) {
        out.add(MapEntry(label, str(value)));
      }
    }

    switch (type) {
      case 'leave':
        if (d['sec'] != null) add('مدة الجلسة', durationLabel(d['sec']));
        break;
      case 'inv':
        add('إضافات', d['add']);
        add('إزالات', d['rem']);
        add('تعديلات', d['chg']);
        if (d['it'] != null) add('عناصر مرصودة', seq(d['it']).join('، '));
        break;
      case 'eq':
        add('الخانة', d['slot']);
        add('قبل', str(d['before'], 'فارغ'));
        add('بعد', str(d['after'], 'فارغ'));
        break;
      case 'gm':
        if (d['from'] != null) add('من', modeLabel(d['from']));
        if (d['to'] != null) add('إلى', modeLabel(d['to']));
        break;
      case 'dim':
        if (d['from'] != null) add('من', dimensionLabel(d['from']));
        if (d['to'] != null) add('إلى', dimensionLabel(d['to']));
        break;
      case 'lim':
        add('العنصر', d['item']);
        add('الحد', d['max']);
        add('العدد', d['count']);
        add('المزال', d['removed']);
        break;
      case 'death':
        add('السبب', d['cause']);
        add('الطرف الآخر', d['by']);
        break;
      case 'pvpb':
        add('الطرف الآخر', d['victim']);
        break;
    }
    if (d['dim'] != null) add('العالم', dimensionLabel(d['dim']));
    if (d['loc'] != null) add('الموقع', seq(d['loc']).join(' / '));
    if (out.isEmpty && type == 'unknown') add('نوع الحدث', type);
    return out;
  }
}

class EventCard extends StatefulWidget {
  final PulseEvent event;
  const EventCard({super.key, required this.event});
  @override
  State<EventCard> createState() => _EventCardState();
}

class _EventCardState extends State<EventCard> {
  bool expanded = false;
  @override
  Widget build(BuildContext c) {
    final event = widget.event;
    final details = expanded ? event.rows : const <MapEntry<String, String>>[];
    return Tile(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => expanded = !expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 39,
                    height: 39,
                    decoration: BoxDecoration(
                      color: ink,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      event.icon,
                      color: event.severity >= 2 ? accent(c) : white,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          event.player,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          dateTimeLabel(event.time == 0 ? null : event.time),
                          style: const TextStyle(fontSize: 11, color: muted),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    color: muted,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            const Divider(),
            if (details.isEmpty)
              const Text(
                'لا توجد تفاصيل إضافية مرسلة لهذا الحدث.',
                style: TextStyle(color: muted),
              ),
            for (final row in details)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(
                        row.key,
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: Text(
                        row.value,
                        softWrap: true,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Tag('معرف ${str(event.data['id'])}'),
                if (event.severity >= 2)
                  const Tag('أولوية مرتفعة', emphasis: true),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class EventFeed extends StatefulWidget {
  final List<PulseEvent> events;
  const EventFeed({super.key, required this.events});
  @override
  State<EventFeed> createState() => _EventFeedState();
}

class _EventFeedState extends State<EventFeed> {
  String filter = 'all', search = '';
  bool recent = false;
  static const filters = {
    'all': 'الكل',
    'server': 'السيرفر',
    'players': 'اللاعبون',
    'items': 'العناصر',
    'protection': 'الحماية',
    'other': 'أخرى',
  };
  @override
  Widget build(BuildContext c) {
    final cutoff =
        DateTime.now()
            .subtract(const Duration(hours: 24))
            .millisecondsSinceEpoch;
    final term = normalize(search);
    final shown =
        widget.events
            .where(
              (e) =>
                  (filter == 'all' || e.category == filter) &&
                  (!recent || e.time >= cutoff) &&
                  (term.isEmpty ||
                      normalize(
                        '${e.title} ${e.player} ${e.rows.map((r) => r.value).join(' ')}',
                      ).contains(term)),
            )
            .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading(
          'سجل النشاط',
          '${widget.events.length} حدثاً في آخر دفعة من الجسر',
        ),
        TextField(
          onChanged: (v) => setState(() => search = v),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'ابحث عن لاعب أو حدث',
          ),
        ),
        const SizedBox(height: 12),
        SectionStrip(
          index: filters.keys.toList().indexOf(filter),
          labels: filters.values.toList(),
          select: (i) => setState(() => filter = filters.keys.elementAt(i)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('آخر 24 ساعة فقط'),
          value: recent,
          onChanged: (v) => setState(() => recent = v),
        ),
        Text(
          '${shown.length} نتيجة',
          style: const TextStyle(color: muted, fontSize: 12),
        ),
        const SizedBox(height: 8),
        if (shown.isEmpty)
          const Blank(
            icon: Icons.history,
            title: 'لا توجد نتائج',
            detail: 'غيّر التصفية أو انتظر أحداثاً جديدة.',
          ),
        for (final e in shown)
          Padding(
            key: ValueKey('${e.data['id']}-${e.time}'),
            padding: const EdgeInsets.only(bottom: 8),
            child: EventCard(event: e),
          ),
      ],
    );
  }
}
