import 'navigation.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'admin.dart';
import 'data.dart';
import 'design.dart';
import 'events.dart';
import 'player_studio.dart';
import 'item_textures.dart';

const _expectedBridge = '0.4.0-dev.2';
const _actions = {
  'tempban': 'حظر مؤقت',
  'unban': 'رفع الحظر',
  'kick': 'طرد',
  'warn': 'تحذير',
  ...studioActionLabels,
};
bool _supportedBridge(Object? v) => v == _expectedBridge || supportedStudio(v);
const _states = {
  'pending': 'ينتظر الجسر',
  'running': 'قيد التنفيذ',
  'done': 'تم التنفيذ',
  'failed': 'فشل التنفيذ',
};

bool _fresh(Object? at) {
  if (at is! num) return false;
  final age = DateTime.now().millisecondsSinceEpoch - at;
  return age >= -60000 && age < 30000;
}

String _key(String name) =>
    'p_${name.toLowerCase().runes.map((c) => c.toRadixString(16)).join('_')}';
List<Map<String, dynamic>> _maps(Object? v) =>
    seq(v).map(obj).where((m) => m.isNotEmpty).toList();
bool _finite(Object? v) => v is num && v.isFinite;
String _name(Map<String, dynamic> m) => str(m['name']);
Map<String, dynamic> _action(Object? v) {
  try {
    return obj(jsonDecode(str(v, '')));
  } catch (_) {
    return {};
  }
}

String _status(String name, List<Map<String, dynamic>> live, bool fresh) {
  if (!fresh) return 'غير مؤكد';
  return live.any((p) => _key(_name(p)) == _key(name)) ? 'متصل' : 'غير متصل';
}

class ObserverCenter extends StatefulWidget {
  final Store store;
  final List<Map<String, dynamic>> players;
  final bool snapshotFresh;
  final Widget legacy;
  const ObserverCenter({
    super.key,
    required this.store,
    required this.players,
    required this.snapshotFresh,
    required this.legacy,
  });
  @override
  State<ObserverCenter> createState() => _ObserverCenterState();
}

class _ObserverCenterState extends State<ObserverCenter> {
  int section = 0;
  String search = '', filter = 'all';
  int shown = 40;
  @override
  Widget build(BuildContext c) => DataView(
    query: widget.store.ref('observer/meta'),
    render: (c, v) {
      final meta = obj(v);
      if (!_supportedBridge(meta['version'])) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Tile(
              child: Text(
                'وضع التوافق: حدّث الجسر إلى dev2 لتفعيل الملفات المحفوظة والعقوبات. البيانات أدناه من الجسر السابق.',
                style: TextStyle(color: muted),
              ),
            ),
            const SizedBox(height: 12),
            widget.legacy,
          ],
        );
      }
      final bridgeFresh = _fresh(meta['at']) && widget.snapshotFresh;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Heading('مركز اللاعبين', 'DAMAR OBSERVER • مراقبة نشاط اللعبة'),
          Tile(
            child: Row(
              children: [
                Icon(
                  bridgeFresh
                      ? Icons.sensors_rounded
                      : Icons.warning_amber_rounded,
                  color: bridgeFresh ? white : crimson,
                  size: 26,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bridgeFresh
                            ? 'الجسر يرسل البيانات'
                            : 'لا توجد مزامنة حديثة',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'آخر وصول: ${dateTimeLabel(meta['at'])}',
                        style: const TextStyle(fontSize: 11, color: muted),
                      ),
                      Text(
                        'Bridge ${str(meta['version'])}',
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontSize: 11, color: muted),
                      ),
                    ],
                  ),
                ),
                Tag(bridgeFresh ? 'حديث' : 'قديم', emphasis: !bridgeFresh),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionStrip(
            index: section,
            labels: const ['اللاعبون', 'الحظر', 'سجل الإدارة', 'التنبيهات'],
            select: (i) => setState(() => section = i),
          ),
          const SizedBox(height: 12),
          if (section == 0) ...[
            TextField(
              onChanged:
                  (v) => setState(() {
                    search = v;
                    shown = 40;
                  }),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'اسم اللاعب داخل اللعبة',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final e
                    in {
                      'all': 'الكل',
                      'online': 'متصل',
                      'offline': 'غير متصل',
                    }.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: filter == e.key,
                    onSelected:
                        (_) => setState(() {
                          filter = e.key;
                          shown = 40;
                        }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            DataView(
              filterKey: 'roster250',
              query: widget.store
                  .ref('observer/roster')
                  .orderByChild('lastSeen')
                  .limitToLast(250),
              render: (c, v) {
                final saved = obj(v).map((k, v) => MapEntry(k, obj(v)));
                // Include players not yet mirrored in roster, without fabricating detail records.
                for (final p in widget.players) {
                  final name = _name(p);
                  saved.putIfAbsent(_key(name), () => p);
                }
                final statuses = {
                  for (final e in saved.entries)
                    e.key: _status(
                      _name(e.value),
                      widget.players,
                      widget.snapshotFresh,
                    ),
                };
                final entries =
                    saved.entries.where((e) {
                        final name = _name(e.value), status = statuses[e.key];
                        return name.toLowerCase().contains(
                              search.trim().toLowerCase(),
                            ) &&
                            (filter == 'all' ||
                                (filter == 'online' && status == 'متصل') ||
                                (filter == 'offline' && status == 'غير متصل'));
                      }).toList()
                      ..sort((a, b) {
                        final aLive = statuses[a.key] == 'متصل',
                            bLive = statuses[b.key] == 'متصل';
                        if (aLive != bLive) return aLive ? -1 : 1;
                        final aAt = a.value['lastSeen'],
                            bAt = b.value['lastSeen'];
                        return (bAt is num ? bAt : 0).compareTo(
                          aAt is num ? aAt : 0,
                        );
                      });
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${entries.length} نتيجة • حتى 250 ملفاً محفوظاً حديثاً',
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                    const SizedBox(height: 9),
                    if (!widget.snapshotFresh)
                      const Tile(
                        child: Text(
                          'لا يمكن تأكيد اتصال أي لاعب حالياً.',
                          style: TextStyle(color: muted),
                        ),
                      ),
                    if (entries.isEmpty)
                      const Blank(
                        icon: Icons.group_outlined,
                        title: 'لا توجد نتائج',
                        detail: 'انتظر وصول الملفات أو غيّر البحث.',
                      ),
                    for (final e in entries.take(shown))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _PlayerRow(
                          data: e.value,
                          status: statuses[e.key]!,
                          onTap:
                              () => Navigator.of(c).push(
                                MaterialPageRoute(
                                  builder:
                                      (_) => ObserverProfile(
                                        store: widget.store,
                                        id: e.key,
                                        name: _name(e.value),
                                      ),
                                ),
                              ),
                        ),
                      ),
                    if (entries.length > shown)
                      OutlinedButton(
                        onPressed: () => setState(() => shown += 40),
                        child: const Text('عرض المزيد'),
                      ),
                  ],
                );
              },
            ),
          ] else if (section == 1)
            _BanList(store: widget.store, ready: bridgeFresh)
          else
            _Audit(
              store: widget.store,
              alertsOnly: section == 3,
              bridgeFresh: bridgeFresh,
            ),
        ],
      );
    },
  );
}

class _PlayerRow extends StatelessWidget {
  final Map<String, dynamic> data;
  final String status;
  final VoidCallback onTap;
  const _PlayerRow({
    required this.data,
    required this.status,
    required this.onTap,
  });
  @override
  Widget build(BuildContext c) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(17),
    child: Tile(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: ink,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: line),
            ),
            child: const Icon(Icons.person_outline),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _name(data),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${dimensionLabel(data['dimension'])} • ${modeLabel(data['mode'])}',
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
                Text(
                  'آخر رصد: ${dateTimeLabel(data['lastSeen'])}',
                  style: const TextStyle(color: muted, fontSize: 10),
                ),
              ],
            ),
          ),
          Tag(status, emphasis: status == 'متصل'),
          const Icon(Icons.chevron_left, color: muted, size: 20),
        ],
      ),
    ),
  );
}

class ObserverProfile extends StatefulWidget {
  final Store store;
  final String id, name;
  const ObserverProfile({
    super.key,
    required this.store,
    required this.id,
    required this.name,
  });
  @override
  State<ObserverProfile> createState() => _ObserverProfileState();
}

class _ObserverProfileState extends State<ObserverProfile> {
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && TickerMode.of(context)) setState(() {});
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => DefaultTabController(
    length: 6,
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          MediaQuery.sizeOf(c).height > 480 ? 'ملف اللاعب' : widget.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        bottom: const TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(text: 'نظرة'),
            Tab(text: 'المخزون'),
            Tab(text: 'المعدات'),
            Tab(text: 'الإحصائيات'),
            Tab(text: 'الحركة'),
            Tab(text: 'السجل'),
          ],
        ),
      ),
      body: DataView(
        query: widget.store.ref('observer/details/${widget.id}'),
        render: (c, v) {
          if (v == null) {
            return const Blank(
              icon: Icons.hourglass_empty,
              title: 'الملف لم يصل بعد',
              detail: 'انتظر مزامنة الجسر. لا توجد تفاصيل متاحة حالياً.',
            );
          }
          final p = obj(v);
          return DataView(
            query: widget.store.ref('snapshot'),
            render: (c, s) {
              final snapshot = obj(s),
                  live = _maps(snapshot['players']),
                  status = _status(widget.name, live, _fresh(snapshot['at']));
              return Column(
                children: [
                  if (MediaQuery.sizeOf(c).height > 480)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                      child: PlayerStudioHeader(
                        name: widget.name,
                        status: status,
                        profile: p,
                      ),
                    ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _Overview(
                          p: p,
                          store: widget.store,
                          ready: _fresh(snapshot['at']),
                          online: status == 'متصل',
                          name: widget.name,
                        ),
                        _Inventory(
                          p: p,
                          store: widget.store,
                          name: widget.name,
                          online: status == 'متصل',
                        ),
                        _Equipment(p: p),
                        PlayerStudioStatistics(profile: p),
                        _Track(p: p),
                        _Sessions(p: p),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    ),
  );
}

class _Field extends StatelessWidget {
  final String label, value;
  const _Field(this.label, this.value);
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: muted, fontSize: 12),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ),
      ],
    ),
  );
}

class _Overview extends StatelessWidget {
  final Map<String, dynamic> p;
  final Store store;
  final bool ready, online;
  final String name;
  const _Overview({
    required this.p,
    required this.store,
    required this.ready,
    required this.online,
    required this.name,
  });
  @override
  Widget build(BuildContext c) {
    final stats = obj(p['stats']);
    final sessions = _maps(p['sessions']);
    final session = sessions.isEmpty ? {} : sessions.last;
    final observed = session['startedAt'], last = p['lastSeen'];
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        PlayerVitalsCard(profile: p),
        const SizedBox(height: 12),
        StudioControls(store: store, name: name, profile: p, online: online),
        const SizedBox(height: 12),
        Tile(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Heading('سجل مختصر', 'بيانات اللعب والجلسة'),
              _Field('وفيات اللعبة', str(stats['deaths'])),
              _Field('مرات الدخول', str(stats['joins'])),
              _Field(
                'مدة اللعب المسجلة في المود',
                durationLabel(stats['playtimeSec']),
              ),
              _Field(
                'مدة الجلسة إلى آخر رصد',
                durationLabel(
                  observed is num && last is num
                      ? (last - observed) / 1000
                      : null,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Tile(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Heading('التأثيرات', 'وقت التأثير في اللقطة الأخيرة'),
              if (p['effectsAvailable'] != true)
                const Text('غير متاح')
              else if (_maps(p['effects']).isEmpty)
                const Text('لا توجد تأثيرات')
              else
                for (final e in _maps(p['effects']))
                  _Field(
                    str(e['id']),
                    '${str(e['level'])} • ${str(e['seconds'])} ث',
                  ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        DataView(
          query: store.ref('observer/meta'),
          render:
              (c, v) => _ActionPanel(
                store: store,
                name: name,
                ready:
                    ready &&
                    _fresh(obj(v)['at']) &&
                    _supportedBridge(obj(v)['version']),
              ),
        ),
      ],
    );
  }
}

class _ActionPanel extends StatefulWidget {
  final Store store;
  final String name;
  final bool ready, onlyUnban;
  const _ActionPanel({
    required this.store,
    required this.name,
    required this.ready,
    this.onlyUnban = false,
  });
  @override
  State<_ActionPanel> createState() => _ActionPanelState();
}

class _ActionPanelState extends State<_ActionPanel> {
  late final connection = widget.store.connection;
  bool busy = false;
  Future<void> submit(String action) async {
    if (busy || !widget.ready) return;
    setState(() => busy = true);
    try {
      final request = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => _ActionDialog(action: action, name: widget.name),
      );
      if (request == null || !mounted) return;
      final meta = obj((await widget.store.ref('observer/meta').get()).value);
      if (!_fresh(meta['at']) || !_supportedBridge(meta['version'])) {
        if (mounted) toast(context, 'الجسر لا يرسل تحديثات حديثة.');
        return;
      }
      await widget.store.job('observerAction', jsonEncode(request));
      if (mounted) {
        toast(
          context,
          'تم تسجيل الطلب، راجع سجل الإدارة لمعرفة النتيجة الفعلية.',
        );
      }
    } catch (e) {
      if (mounted) toast(context, explain(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => Tile(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.onlyUnban)
          const Heading(
            'الإجراءات الإدارية',
            'تنفيذ مباشر من الجسر، بعد التأكيد',
          ),
        StreamBuilder<DatabaseEvent>(
          stream: connection,
          builder: (c, s) {
            final enabled =
                widget.ready && s.data?.snapshot.value == true && !busy;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.ready || s.data?.snapshot.value != true)
                  const Text(
                    'الإجراءات معطلة: اتصال غير مؤكد.',
                    style: TextStyle(color: crimson),
                  ),
                const SizedBox(height: 8),
                if (widget.onlyUnban)
                  OutlinedButton(
                    onPressed: enabled ? () => submit('unban') : null,
                    child: const Text('رفع الحظر'),
                  )
                else ...[
                  FilledButton.icon(
                    onPressed: enabled ? () => submit('tempban') : null,
                    icon: const Icon(Icons.block),
                    label: const Text('حظر مؤقت'),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 7,
                    runSpacing: 6,
                    children: [
                      for (final e
                          in {
                            'unban': 'رفع الحظر',
                            'kick': 'طرد',
                            'warn': 'تحذير',
                          }.entries)
                        OutlinedButton(
                          onPressed: enabled ? () => submit(e.key) : null,
                          child: Text(e.value),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'الحظر مرتبط باسم Minecraft وليس XUID. الطرد والتحذير يتطلبان وجود اللاعب داخل اللعبة.',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _ActionDialog extends StatefulWidget {
  final String action, name;
  const _ActionDialog({required this.action, required this.name});
  @override
  State<_ActionDialog> createState() => _ActionDialogState();
}

class _ActionDialogState extends State<_ActionDialog> {
  final reason = TextEditingController(),
      minutes = TextEditingController(text: '60');
  String error = '';
  @override
  void dispose() {
    reason.dispose();
    minutes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => AlertDialog(
    title: Text('${_actions[widget.action]} • ${widget.name}'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.action == 'tempban') ...[
            TextField(
              controller: minutes,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'المدة بالدقائق (1–43200)',
              ),
            ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 5,
              children: [
                for (final e
                    in {'ساعة': 60, 'يوم': 1440, 'أسبوع': 10080}.entries)
                  ActionChip(
                    label: Text(e.key),
                    onPressed: () => minutes.text = '${e.value}',
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          TextField(
            controller: reason,
            maxLength: 180,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'سبب الإجراء'),
          ),
          if (error.isNotEmpty)
            Text(error, style: const TextStyle(color: crimson)),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
      FilledButton(
        onPressed: () {
          final n = int.tryParse(minutes.text.trim()), r = reason.text.trim();
          final request = <String, dynamic>{
            'action': widget.action,
            'name': widget.name,
            'reason': r,
            'requestedAt': DateTime.now().millisecondsSinceEpoch,
            if (widget.action == 'tempban') 'minutes': n,
          };
          if (r.isEmpty ||
              r.contains(RegExp(r'[\u0000-\u001f\u007f§]')) ||
              jsonEncode(request).length > 500 ||
              (widget.action == 'tempban' &&
                  (n == null || n < 1 || n > 43200))) {
            setState(() => error = 'أدخل سبباً صالحاً ومدة ضمن الحدود.');
            return;
          }
          Navigator.pop(c, request);
        },
        child: const Text('تأكيد التنفيذ'),
      ),
    ],
  );
}

class _Inventory extends StatelessWidget {
  final Map<String, dynamic> p;
  final Store store;
  final String name;
  final bool online;
  const _Inventory({
    required this.p,
    required this.store,
    required this.name,
    required this.online,
  });
  @override
  Widget build(BuildContext c) {
    final inv = obj(p['inventory']),
        rawSize = inv['size'],
        slots = obj(inv['slots']);
    if (p['inventoryAvailable'] != true ||
        rawSize is! num ||
        !rawSize.isFinite ||
        rawSize < 1 ||
        rawSize > 256) {
      return const Blank(
        icon: Icons.inventory_2_outlined,
        title: 'المخزون غير متاح',
        detail: 'لم يتمكن المود من قراءة الخانات.',
      );
    }
    final size = rawSize.toInt(), hotbar = math.min(9, size);
    Widget group(String label, int begin, int end) => Tile(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              label,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
          LayoutBuilder(
            builder: (c, constraints) {
              final count = math.max(
                3,
                math.min(6, (constraints.maxWidth / 63).floor()),
              );
              return GridView.builder(
                primary: false,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: count,
                  mainAxisSpacing: 5,
                  crossAxisSpacing: 5,
                  mainAxisExtent:
                      85 +
                      math.max(0.0, MediaQuery.textScalerOf(c).scale(20) - 20),
                ),
                itemCount: end - begin,
                itemBuilder: (c, index) {
                  final i = begin + index,
                      s = obj(slots['s$i']),
                      active = inv['selected'] == i;
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap:
                        s.isEmpty
                            ? null
                            : () => _itemDialog(
                              c,
                              s,
                              control: StudioControls(
                                store: store,
                                name: name,
                                profile: p,
                                online: online,
                                slot: {...s, 'index': i},
                              ),
                            ),
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: active ? accent(c).withValues(alpha: .10) : ink,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: active ? accent(c) : line,
                          width: active ? 1.7 : 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 9,
                                ),
                              ),
                              const Spacer(),
                              if (s.isNotEmpty)
                                Text(
                                  '×${str(s['amount'])}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                            ],
                          ),
                          Expanded(
                            child: Center(
                              child:
                                  s.isEmpty
                                      ? const Icon(
                                        Icons.remove,
                                        color: line,
                                        size: 20,
                                      )
                                      : FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: ItemTextureImage(
                                          itemId: str(s['id']),
                                          size: 42,
                                          fallbackColor: muted,
                                        ),
                                      ),
                            ),
                          ),
                          Text(
                            s.isEmpty
                                ? 'فارغ'
                                : str(
                                  s['id'],
                                ).split(':').last.replaceAll('_', ' '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Heading(
          'مخزون اللاعب',
          '${slots.length} من $size خانة مشغولة • اضغط على العنصر للتفاصيل',
        ),
        group('الخانات السريعة', 0, hotbar),
        const SizedBox(height: 12),
        if (size > hotbar) group('المخزون الرئيسي', hotbar, size),
        const SizedBox(height: 10),
        const Text(
          'الإطار الأحمر يحدد الخانة المختارة. صور البلوكات تعرض سطحها؛ العناصر غير المدعومة تظهر برمز بديل.',
          style: TextStyle(color: muted, fontSize: 12),
        ),
        const SizedBox(height: 10),
        const Text(
          'صور العناصر: Faithful 64x • faithfulpack.net',
          style: TextStyle(color: muted, fontSize: 11),
        ),
      ],
    );
  }
}

Future<void> _itemDialog(
  BuildContext c,
  Map<String, dynamic> item, {
  Widget? control,
}) async {
  await showDialog<void>(
    context: c,
    builder:
        (c) => AlertDialog(
          title: Text(str(item['id'])),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 112,
                    height: 112,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: ink,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: line),
                    ),
                    child: ItemTextureImage(
                      itemId: str(item['id']),
                      size: 80,
                      fallbackColor: muted,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  resolveItemTexture(str(item['id'])) == null
                      ? 'الصورة غير متاحة لهذا المعرّف'
                      : resolveItemTexture(str(item['id']))?.kind ==
                          ItemTextureKind.block
                      ? 'صورة سطح البلوك • Faithful 64x'
                      : 'Faithful 64x',
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
                const SizedBox(height: 10),
                _Field('العدد', str(item['amount'])),
                if (item['maxDurability'] != null)
                  _Field(
                    'ضرر المتانة',
                    '${str(item['damage'])} / ${str(item['maxDurability'])}',
                  ),
                if (item['enchantmentsAvailable'] != true)
                  const Text('التطويرات غير متاحة أو غير مدعومة')
                else if (_maps(item['enchantments']).isEmpty)
                  const Text('لا توجد تطويرات')
                else
                  for (final e in _maps(item['enchantments']))
                    _Field(str(e['id']), str(e['level'])),
                if (control != null) ...[const SizedBox(height: 12), control],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('إغلاق'),
            ),
          ],
        ),
  );
}

class _Equipment extends StatelessWidget {
  final Map<String, dynamic> p;
  const _Equipment({required this.p});
  @override
  Widget build(BuildContext c) {
    if (p['equipmentAvailable'] != true) {
      return const Blank(
        icon: Icons.checkroom_outlined,
        title: 'العتاد غير متاح',
        detail: 'لم يصل من الجسر.',
      );
    }
    final items = obj(p['equipment']);
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Heading('تجهيزات اللاعب', 'الدروع واليدان'),
        for (final e
            in {
              'head': 'الرأس',
              'chest': 'الصدر',
              'legs': 'الساقان',
              'feet': 'القدمان',
              'mainhand': 'اليد الرئيسية',
              'offhand': 'اليد الثانية',
            }.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Tile(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading:
                    items[e.key] == null || obj(items[e.key])['empty'] == true
                        ? const Icon(Icons.checkroom_outlined, color: muted)
                        : ItemTextureImage(
                          itemId: str(obj(items[e.key])['id']),
                          size: 42,
                          fallbackColor: muted,
                        ),
                title: Text(e.value),
                subtitle: Text(
                  items[e.key] == null
                      ? 'غير متاح'
                      : obj(items[e.key])['empty'] == true
                      ? 'فارغ'
                      : str(obj(items[e.key])['id']),
                ),
                onTap:
                    items[e.key] != null && obj(items[e.key])['empty'] != true
                        ? () => _itemDialog(c, obj(items[e.key]))
                        : null,
                trailing:
                    items[e.key] != null && obj(items[e.key])['empty'] != true
                        ? const Icon(Icons.chevron_left)
                        : null,
              ),
            ),
          ),
      ],
    );
  }
}

class _Track extends StatefulWidget {
  final Map<String, dynamic> p;
  const _Track({required this.p});
  @override
  State<_Track> createState() => _TrackState();
}

class _TrackState extends State<_Track> {
  String dimension = '';
  @override
  Widget build(BuildContext c) {
    final all =
        _maps(
          widget.p['track'],
        ).where((p) => _finite(p['x']) && _finite(p['z'])).toList();
    final dims = all.map((p) => str(p['dimension'])).toSet().toList();
    final selected =
        dims.contains(dimension)
            ? dimension
            : (dims.contains(widget.p['dimension'])
                ? str(widget.p['dimension'])
                : (dims.isEmpty ? '' : dims.last));
    // Keep transitions between dimensions as breaks, not fictitious paths.
    final points = all.where((p) => p['dimension'] == selected).toList();
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Heading(
          'مسار الحركة',
          'رادار X/Z لعينات مسجلة، وليس خريطة تضاريس',
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final d in dims)
              ChoiceChip(
                label: Text(dimensionLabel(d)),
                selected: selected == d,
                onSelected: (_) => setState(() => dimension = d),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (points.isEmpty)
          const Blank(
            icon: Icons.map_outlined,
            title: 'لا يوجد مسار',
            detail: 'انتظر وصول عينات الموقع.',
          )
        else
          Tile(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 5,
                    child: SizedBox(
                      height: 240,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _PathPainter(all, selected, accent(c)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'اسحب وكبّر بإصبعين • شمال −Z',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
                _Field('عدد العينات', str(points.length)),
                _Field('أول عينة', dateTimeLabel(points.first['at'])),
                _Field('آخر عينة', dateTimeLabel(points.last['at'])),
                _Field(
                  'آخر إحداثيات',
                  'X ${str(points.last['x'])} / Z ${str(points.last['z'])}',
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        const Text(
          'الخط يربط العينات فقط؛ لا يعني أن اللاعب تحرك فعلاً على الخط بين كل نقطتين.',
          style: TextStyle(color: muted, fontSize: 12),
        ),
      ],
    );
  }
}

class _PathPainter extends CustomPainter {
  final List<Map<String, dynamic>> all;
  final String dim;
  final Color color;
  _PathPainter(this.all, this.dim, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final ps = all.where((p) => p['dimension'] == dim).toList();
    if (ps.isEmpty) return;
    final xs = ps.map((p) => (p['x'] as num).toDouble()).toList(),
        zs = ps.map((p) => (p['z'] as num).toDouble()).toList();
    final minX = xs.reduce(math.min),
        maxX = xs.reduce(math.max),
        minZ = zs.reduce(math.min),
        maxZ = zs.reduce(math.max);
    final span = math.max(16.0, math.max(maxX - minX, maxZ - minZ));
    final scale = math.max(1.0, math.min(size.width, size.height) - 30) / span;
    final grid =
        Paint()
          ..color = line
          ..strokeWidth = 1;
    canvas.drawRect(Offset.zero & size, Paint()..color = ink);
    for (int i = 1; i < 10; i++) {
      final x = size.width * i / 10, y = size.height * i / 10;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    Offset? prev, last;
    final pathPaint =
        Paint()
          ..color = color
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round;
    for (final p in all) {
      if (p['dimension'] != dim) {
        prev = null;
        continue;
      }
      final o = Offset(
        size.width / 2 + ((p['x'] as num) - (minX + maxX) / 2) * scale,
        size.height / 2 + ((p['z'] as num) - (minZ + maxZ) / 2) * scale,
      );
      if (prev != null) canvas.drawLine(prev, o, pathPaint);
      canvas.drawCircle(o, 2, pathPaint);
      prev = o;
      last = o;
    }
    if (last != null) {
      canvas.drawCircle(last, 7, Paint()..color = white);
      canvas.drawCircle(last, 4, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _PathPainter old) => true;
}

class _Sessions extends StatelessWidget {
  final Map<String, dynamic> p;
  const _Sessions({required this.p});
  @override
  Widget build(BuildContext c) {
    final sessions = _maps(p['sessions']).reversed,
        events = _maps(p['timeline']).reversed;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Heading('الجلسات', 'آخر 20 جلسة مرصودة منذ تثبيت الجسر الجديد'),
        if (sessions.isEmpty) const Text('لا توجد جلسات محفوظة.'),
        for (final s in sessions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Tile(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.schedule),
                      const SizedBox(width: 8),
                      Expanded(child: Text(dateTimeLabel(s['startedAt']))),
                      Tag(
                        s['endedAt'] == null
                            ? 'لم يسجل خروج'
                            : s['endKind'] == 'leave'
                            ? 'مغادرة'
                            : 'نهاية تقديرية',
                      ),
                    ],
                  ),
                  _Field(
                    'البداية',
                    s['startKind'] == 'spawn'
                        ? 'ظهور أولي داخل اللعبة'
                        : 'أول رصد',
                  ),
                  _Field('النهاية', dateTimeLabel(s['endedAt'])),
                  if (s['startedAt'] is num && s['endedAt'] is num)
                    _Field(
                      'المدة',
                      durationLabel(
                        ((s['endedAt'] as num) - (s['startedAt'] as num)) /
                            1000,
                      ),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        const Heading('نشاط اللاعب', 'آخر الأحداث المسجلة في المود'),
        if (events.isEmpty) const Text('لا توجد أحداث محفوظة.'),
        for (final e in events)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Tile(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(str(e['text']).replaceAll(RegExp(r'<[^>]*>'), '')),
                  Text(
                    dateTimeLabel(e['t']),
                    style: const TextStyle(color: muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _BanList extends StatelessWidget {
  final Store store;
  final bool ready;
  const _BanList({required this.store, required this.ready});
  @override
  Widget build(BuildContext c) => DataView(
    filterKey: 'byExpiry100',
    query: store.ref('observer/bans').orderByChild('until').limitToLast(100),
    render: (c, v) {
      final now = DateTime.now().millisecondsSinceEpoch;
      final bans =
          obj(v).values
              .map(obj)
              .where((b) => b['until'] is num && (b['until'] as num) > now)
              .toList()
            ..sort((a, b) => (a['until'] as num).compareTo(b['until'] as num));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Heading(
            'الحظر المؤقت',
            '${bans.length} حظر غير منتهٍ من آخر 100 سجل • حسب آخر مزامنة',
          ),
          if (bans.isEmpty)
            const Tile(child: Text('لا يوجد حظر مؤقت ظاهر في السجل.')),
          for (final b in bans)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Tile(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            str(b['name']),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                        ),
                        const Tag('حظر مؤقت', emphasis: true),
                      ],
                    ),
                    _Field('السبب', str(b['reason'])),
                    _Field('ينتهي', dateTimeLabel(b['until'])),
                    _Field('المنفذ', str(b['by'])),
                    _ActionPanel(
                      store: store,
                      name: str(b['name']),
                      ready: ready,
                      onlyUnban: true,
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          const Text(
            'تنتهي العقوبة حسب ساعة السيرفر، وقد يختلف العرض إذا كانت ساعة الهاتف غير دقيقة.',
            style: TextStyle(color: muted, fontSize: 12),
          ),
        ],
      );
    },
  );
}

class _Audit extends StatefulWidget {
  final Store store;
  final bool alertsOnly, bridgeFresh;
  const _Audit({
    required this.store,
    required this.alertsOnly,
    required this.bridgeFresh,
  });
  @override
  State<_Audit> createState() => _AuditState();
}

class _AuditState extends State<_Audit> {
  String search = '', filter = 'all';
  @override
  Widget build(BuildContext c) => DataView(
    filterKey: 'observerActions100',
    query: widget.store
        .ref('jobs')
        .orderByChild('kind')
        .equalTo('observerAction')
        .limitToLast(100),
    render: (c, v) {
      final entries =
          obj(v).entries.where((e) {
              final j = obj(e.value), a = _action(j['text']);
              if (widget.alertsOnly && j['state'] != 'failed') return false;
              if (!widget.alertsOnly &&
                  filter != 'all' &&
                  j['state'] != filter) {
                return false;
              }
              return '${a['name']} ${a['reason']} ${j['uid']} ${a['action']}'
                  .toLowerCase()
                  .contains(search.toLowerCase().trim());
            }).toList()
            ..sort((a, b) => b.key.compareTo(a.key));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Heading(
            widget.alertsOnly ? 'تنبيهات التشغيل' : 'سجل إدارة اللاعبين',
            widget.alertsOnly
                ? 'أخطاء التنفيذ وحالة المزامنة • داخل التطبيق'
                : 'آخر 100 إجراء مع نتيجة الجسر',
          ),
          if (widget.alertsOnly && !widget.bridgeFresh)
            const Tile(
              child: Text(
                'تنبيه: لا توجد مزامنة حديثة مؤكدة من الجسر.',
                style: TextStyle(color: crimson),
              ),
            ),
          TextField(
            onChanged: (v) => setState(() => search = v),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: 'بحث باللاعب أو السبب أو UID',
            ),
          ),
          if (!widget.alertsOnly)
            Wrap(
              spacing: 5,
              children: [
                for (final e in {'all': 'الكل', ..._states}.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: filter == e.key,
                    onSelected: (_) => setState(() => filter = e.key),
                  ),
              ],
            ),
          const SizedBox(height: 10),
          if (entries.isEmpty) const Tile(child: Text('لا توجد سجلات مطابقة.')),
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _AuditCard(id: e.key, job: obj(e.value)),
            ),
        ],
      );
    },
  );
}

class _AuditCard extends StatelessWidget {
  final String id;
  final Map<String, dynamic> job;
  const _AuditCard({required this.id, required this.job});
  @override
  Widget build(BuildContext c) {
    final a = _action(job['text']);
    return Tile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_actions[a['action']] ?? 'إجراء'} • ${str(a['name'])}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              Tag(
                _states[job['state']] ?? 'غير معروف',
                emphasis: job['state'] == 'failed',
              ),
            ],
          ),
          _Field('السبب', str(a['reason'])),
          if (a['minutes'] != null)
            _Field('المدة', '${str(a['minutes'])} دقيقة'),
          _Field('وقت الطلب', dateTimeLabel(job['at'])),
          if (job['finished'] != null)
            _Field('انتهى', dateTimeLabel(job['finished'])),
          _Field('UID الأدمن', str(job['uid'])),
          if (job['result'] != null)
            Text(str(job['result']), style: const TextStyle(color: muted)),
          Text('ID: $id', style: const TextStyle(fontSize: 10, color: muted)),
        ],
      ),
    );
  }
}

