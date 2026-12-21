import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'admin.dart';
import 'data.dart';
import 'design.dart';
import 'events.dart';
import 'item_textures.dart';

const studioBridgeVersion = '0.4.0-dev.2.3';
bool supportedStudio(Object? version) =>
    version == studioBridgeVersion || version == '0.4.0-dev.2.1';
const studioActionLabels = <String, String>{
  'heal': 'استعادة الصحة',
  'feed': 'ملء جوع الشخصية',
  'gamemode': 'تغيير نمط اللعب',
  'teleport': 'نقل اللاعب',
  'reset_xp': 'تصفير الخبرة',
  'clear_inventory': 'تفريغ المخزون',
  'clear_slot': 'إفراغ هذه الخانة',
};
const _dangerActions = {'reset_xp', 'clear_inventory', 'clear_slot'};
const _modeNames = {
  'survival': 'نجاة',
  'creative': 'إبداعي',
  'adventure': 'مغامرة',
  'spectator': 'متفرج',
};
const _dimensions = {
  'minecraft:overworld': 'العالم الرئيسي',
  'minecraft:nether': 'النذر',
  'minecraft:the_end': 'الإند',
};
bool studioFresh(Object? at) {
  if (at is! num || !at.isFinite) return false;
  final age = DateTime.now().millisecondsSinceEpoch - at;
  return age >= -60000 && age < 30000;
}

String _num(Object? value) {
  if (value is! num || !value.isFinite) return '—';
  return value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(1);
}

double? _frac(Object? value, Object? max) {
  if (value is! num ||
      max is! num ||
      !value.isFinite ||
      !max.isFinite ||
      max <= 0) {
    return null;
  }
  return (value / max).clamp(0.0, 1.0).toDouble();
}

class PlayerStudioHeader extends StatelessWidget {
  final String name, status;
  final Map<String, dynamic> profile;
  const PlayerStudioHeader({
    super.key,
    required this.name,
    required this.status,
    required this.profile,
  });
  @override
  Widget build(BuildContext c) {
    final initials =
        name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    return BannerPanel(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xff34212a),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent(c).withValues(alpha: .55)),
            ),
            child: Text(
              initials,
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w900,
                color: accent(c),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  '${dimensionLabel(profile['dimension'])} • ${modeLabel(profile['mode'])}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: muted, fontSize: 12),
                ),
                Text(
                  'آخر رصد: ${dateTimeLabel(profile['lastSeen'])}',
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
              ],
            ),
          ),
          Tag(status, emphasis: status == 'متصل'),
        ],
      ),
    );
  }
}

class PlayerVitalsCard extends StatelessWidget {
  final Map<String, dynamic> profile;
  const PlayerVitalsCard({super.key, required this.profile});
  @override
  Widget build(BuildContext c) {
    final p = profile, s = obj(p['studio']);
    return Tile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'حالة الشخصية',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              Tag('LV ${_num(p['level'])}'),
            ],
          ),
          const SizedBox(height: 18),
          _Vital(
            icon: Icons.favorite_outline,
            label: 'صحة اللعبة',
            value: _num(p['hp']),
            max: _num(p['maxHp']),
            ratio: _frac(p['hp'], p['maxHp']),
            color: accent(c),
          ),
          const SizedBox(height: 16),
          _Vital(
            icon: Icons.restaurant_outlined,
            label: 'جوع الشخصية',
            value: _num(s['hunger'] ?? p['hunger']),
            max: _num(s['maxHunger']),
            ratio: _frac(s['hunger'], s['maxHunger']),
            color: white,
          ),
          const SizedBox(height: 16),
          _Vital(
            icon: Icons.bolt_outlined,
            label: 'التقدم للمستوى التالي',
            value: _num(s['xpEarned']),
            max: _num(s['xpNext']),
            ratio: _frac(s['xpEarned'], s['xpNext']),
            color: const Color(0xffa9a9a9),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'إجمالي XP',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ),
              Text(
                _num(p['xp']),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const Divider(height: 30),
          Row(
            children: [
              const Icon(Icons.location_on_outlined, size: 19, color: muted),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'الموقع داخل اللعبة',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final a in ['x', 'y', 'z'])
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 4,
                    ),
                    decoration: BoxDecoration(
                      color: ink,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: line),
                    ),
                    child: Column(
                      children: [
                        Text(
                          a.toUpperCase(),
                          style: TextStyle(
                            fontSize: 11,
                            color: accent(c),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _num(p[a]),
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (!studioFresh(p['lastSeen']))
            const Text(
              'القيم من آخر لقطة محفوظة، وليست قراءة مباشرة الآن.',
              style: TextStyle(color: muted, fontSize: 11),
            ),
        ],
      ),
    );
  }
}

class _Vital extends StatelessWidget {
  final IconData icon;
  final String label, value, max;
  final double? ratio;
  final Color color;
  const _Vital({
    required this.icon,
    required this.label,
    required this.value,
    required this.max,
    required this.ratio,
    required this.color,
  });
  @override
  Widget build(BuildContext c) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
          Text(
            max == '—' ? value : '$value / $max',
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ],
      ),
      const SizedBox(height: 7),
      if (ratio == null)
        const Text(
          'لا تتوفر قيمة كاملة للشريط',
          style: TextStyle(color: muted, fontSize: 10),
        )
      else
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 8,
            color: color,
            backgroundColor: line,
          ),
        ),
    ],
  );
}

class PlayerStudioStatistics extends StatelessWidget {
  final Map<String, dynamic> profile;
  const PlayerStudioStatistics({super.key, required this.profile});
  @override
  Widget build(BuildContext c) {
    final p = profile,
        s = obj(p['studio']),
        old = obj(p['stats']),
        death = obj(s['lastDeath']);
    final kills = s['playerKills'], deaths = s['deaths'];
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Heading('الإحصائيات', 'النشاط داخل سيرفر Minecraft'),
        Row(
          children: [
            Expanded(
              child: _Stat(
                icon: Icons.schedule_outlined,
                label: 'وقت اللعب المسجل في المود',
                value: durationLabel(old['playtimeSec']),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _Stat(
                icon: Icons.login_outlined,
                label: 'مرات الدخول المسجلة',
                value: _num(old['joins']),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (s.isEmpty)
          const Tile(
            child: Text(
              'لم تصل إحصائيات Player Studio بعد. حدّث الجسر وادخل باللاعب إلى اللعبة.',
            ),
          )
        else ...[
          Text(
            'منذ: ${dateTimeLabel(s['since'])}',
            style: const TextStyle(color: muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  icon: Icons.build_outlined,
                  label: 'بلوكات مكسورة',
                  value: _num(s['broken']),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Stat(
                  icon: Icons.view_in_ar_outlined,
                  label: 'بلوكات موضوعة',
                  value: _num(s['placed']),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  icon: Icons.sports_esports_outlined,
                  label: 'انتصارات PvP المرصودة',
                  value: _num(kills),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Stat(
                  icon: Icons.flag_outlined,
                  label: 'وفيات اللعبة المرصودة',
                  value: _num(deaths),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Tile(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'الحركة المرصودة',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                ),
                const SizedBox(height: 5),
                Text(
                  '${_num(s['sampledDistance'])}  بلوك تقريباً',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  'عينات محتسبة: ${_num(s['distanceSegments'])} • مستبعدة: ${_num(s['skippedSegments'])}',
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
                const SizedBox(height: 6),
                const Text(
                  'مجموع المسافات بين العينات المقبولة، وليس المسافة الدقيقة لكل خطوة.',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
                const Divider(height: 23),
                Text(
                  'نسبة PvP: ${kills is num && deaths is num && deaths > 0 ? (kills / deaths).toStringAsFixed(2) : '—'}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _BlockRanking(
            label: 'أكثر البلوكات المكسورة',
            raw: s['brokenTypes'],
            supported: obj(s['statsAvailable'])['break'] == true,
            other: s['otherBroken'],
          ),
          const SizedBox(height: 12),
          _BlockRanking(
            label: 'أكثر البلوكات الموضوعة',
            raw: s['placedTypes'],
            supported: obj(s['statsAvailable'])['place'] == true,
            other: s['otherPlaced'],
          ),
          const SizedBox(height: 12),
          Tile(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'آخر موقع وفاة في اللعبة',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 7),
                if (death.isEmpty)
                  const Text(
                    'لم تُرصد بيانات موقع بعد.',
                    style: TextStyle(color: muted),
                  )
                else ...[
                  Text(dimensionLabel(death['dimension'])),
                  Text(
                    'X ${_num(death['x'])}   Y ${_num(death['y'])}   Z ${_num(death['z'])}',
                    textDirection: TextDirection.ltr,
                  ),
                  Text(
                    dateTimeLabel(death['at']),
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const _Stat({required this.icon, required this.label, required this.value});
  @override
  Widget build(BuildContext c) => Tile(
    padding: const EdgeInsets.all(13),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: accent(c), size: 21),
        const SizedBox(height: 9),
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(color: muted, fontSize: 11),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    ),
  );
}

class _BlockRanking extends StatefulWidget {
  final String label;
  final Object? raw, other;
  final bool supported;
  const _BlockRanking({
    required this.label,
    required this.raw,
    required this.supported,
    required this.other,
  });
  @override
  State<_BlockRanking> createState() => _BlockRankingState();
}

class _BlockRankingState extends State<_BlockRanking> {
  bool expanded = false;
  @override
  Widget build(BuildContext c) {
    final rows =
        seq(widget.raw).map(obj).where((r) => r['count'] is num).toList()
          ..sort((a, b) => (b['count'] as num).compareTo(a['count'] as num));
    final max = rows.isEmpty ? 1 : rows.first['count'] as num;
    return Tile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.label,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          if (!widget.supported)
            const Text(
              'الحدث غير مدعوم في الجسر.',
              style: TextStyle(color: muted),
            )
          else if (rows.isEmpty)
            const Text('لم تُسجل أي أحداث بعد.', style: TextStyle(color: muted))
          else
            for (final r in rows.take(expanded ? 100 : 6))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Column(
                  children: [
                    Row(
                      children: [
                        ItemTextureImage(
                          itemId: str(r['id']),
                          size: 25,
                          fallbackColor: muted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            str(r['id']).replaceFirst('minecraft:', ''),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          _num(r['count']),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: _frac(r['count'], max),
                      minHeight: 3,
                      color: accent(c),
                      backgroundColor: line,
                    ),
                  ],
                ),
              ),
          if (widget.supported &&
              widget.other is num &&
              (widget.other as num) > 0)
            Text(
              'أنواع إضافية غير مفصلة: ${_num(widget.other)}',
              style: const TextStyle(color: muted, fontSize: 12),
            ),
          if (rows.length > 6)
            TextButton(
              onPressed: () => setState(() => expanded = !expanded),
              child: Text(expanded ? 'عرض أقل' : 'عرض الأنواع كلها'),
            ),
        ],
      ),
    );
  }
}

class StudioControls extends StatefulWidget {
  final Store store;
  final String name;
  final Map<String, dynamic> profile;
  final bool online;
  final Map<String, dynamic>? slot;
  const StudioControls({
    super.key,
    required this.store,
    required this.name,
    required this.profile,
    required this.online,
    this.slot,
  });
  @override
  State<StudioControls> createState() => _StudioControlsState();
}

class _StudioControlsState extends State<StudioControls> {
  late final connected = widget.store.connection;
  bool busy = false;
  String? lastJob;
  Future<void> submit(String action) async {
    if (busy || !widget.online) return;
    setState(() => busy = true);
    try {
      final request = await showDialog<Map<String, dynamic>>(
        context: context,
        builder:
            (_) => _StudioDialog(
              action: action,
              name: widget.name,
              profile: widget.profile,
              slot: widget.slot,
            ),
      );
      if (request == null || !mounted) return;
      final meta = obj((await widget.store.ref('observer/meta').get()).value);
      final snapshot = obj((await widget.store.ref('snapshot').get()).value);
      final online = seq(snapshot['players'])
          .map(obj)
          .any(
            (p) => str(p['name']).toLowerCase() == widget.name.toLowerCase(),
          );
      if (!supportedStudio(meta['version']) ||
          !studioFresh(meta['at']) ||
          !studioFresh(snapshot['at']) ||
          !online) {
        if (mounted) {
          toast(context, 'تعذر تأكيد الاتصال باللاعب أو بالجسر الجديد.');
        }
        return;
      }
      final text = jsonEncode(request);
      if (text.length > 500) {
        if (mounted) toast(context, 'اختصر السبب أو البيانات.');
        return;
      }
      final id = widget.store.ref('jobs').push();
      if (mounted) setState(() => lastJob = id.key);
      await id
          .set({
            'uid': widget.store.uid,
            'kind': 'observerAction',
            'text': text,
            'state': 'pending',
            'at': ServerValue.timestamp,
          })
          .timeout(const Duration(seconds: 15));
      if (mounted) toast(context, 'تم إرسال الطلب؛ انتظر نتيجة الجسر.');
    } on TimeoutException {
      if (mounted) {
        toast(context, 'لم يتأكد إرسال الطلب. راجع سجل الإدارة قبل تكراره.');
      }
    } catch (e) {
      if (mounted) toast(context, explain(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final actions = obj(obj(widget.profile['studio'])['actions']);
    final selected =
        widget.slot == null
            ? [
              ('heal', Icons.favorite_outline),
              ('feed', Icons.restaurant_outlined),
              ('gamemode', Icons.sports_esports_outlined),
              ('teleport', Icons.location_on_outlined),
              ('reset_xp', Icons.bolt_outlined),
              ('clear_inventory', Icons.delete_outline),
            ]
            : [('clear_slot', Icons.delete_outline)];
    return DataView(
      query: widget.store.ref('observer/meta'),
      render: (c, v) {
        final meta = obj(v),
            bridgeReady =
                supportedStudio(meta['version']) && studioFresh(meta['at']);
        return StreamBuilder<DatabaseEvent>(
          stream: connected,
          builder: (c, s) {
            final enabled =
                bridgeReady &&
                widget.online &&
                s.data?.snapshot.value == true &&
                studioFresh(widget.profile['lastSeen']) &&
                !busy;
            return Tile(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.slot == null
                        ? 'إدارة بيانات الشخصية'
                        : 'إدارة الخانة',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  if (!bridgeReady ||
                      !widget.online ||
                      !studioFresh(widget.profile['lastSeen']))
                    const Text(
                      'التحكم يحتاج جسر Player Studio ولاعباً متصلاً ولقطة حديثة.',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                  for (final e in selected)
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: OutlinedButton.icon(
                        onPressed:
                            enabled && actions[e.$1] == true
                                ? () => submit(e.$1)
                                : null,
                        icon: Icon(
                          e.$2,
                          color:
                              enabled && _dangerActions.contains(e.$1)
                                  ? accent(c)
                                  : null,
                          size: 19,
                        ),
                        label: Text(studioActionLabels[e.$1] ?? e.$1),
                        style: OutlinedButton.styleFrom(
                          alignment: AlignmentDirectional.centerStart,
                          minimumSize: const Size(0, 46),
                        ),
                      ),
                    ),
                  if (bridgeReady && selected.any((e) => actions[e.$1] != true))
                    const Padding(
                      padding: EdgeInsets.only(top: 7),
                      child: Text(
                        'الإجراءات المعطلة غير متاحة عبر API الحالية أو لم تصل معلومات دعمها.',
                        style: TextStyle(color: muted, fontSize: 11),
                      ),
                    ),
                  if (lastJob != null) ...[
                    const Divider(height: 20),
                    DataView(
                      query: widget.store.ref('jobs/$lastJob'),
                      render: (c, v) {
                        final j = obj(v),
                            state = str(j['state'], 'لم يتأكد بعد');
                        const states = {
                          'pending': 'بانتظار الجسر',
                          'running': 'قيد التنفيذ',
                          'done': 'تم التنفيذ',
                          'failed': 'فشل التنفيذ',
                        };
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Tag(
                              states[state] ?? state,
                              emphasis: state == 'failed',
                            ),
                            if (j['result'] != null)
                              Text(
                                str(j['result']),
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _StudioDialog extends StatefulWidget {
  final String action, name;
  final Map<String, dynamic> profile;
  final Map<String, dynamic>? slot;
  const _StudioDialog({
    required this.action,
    required this.name,
    required this.profile,
    required this.slot,
  });
  @override
  State<_StudioDialog> createState() => _StudioDialogState();
}

class _StudioDialogState extends State<_StudioDialog> {
  final reason = TextEditingController(),
      confirm = TextEditingController(),
      x = TextEditingController(),
      y = TextEditingController(),
      z = TextEditingController();
  String mode = 'survival', dimension = 'minecraft:overworld', error = '';
  @override
  void initState() {
    super.initState();
    final m = str(widget.profile['mode']).toLowerCase(),
        d = str(widget.profile['dimension']);
    if (_modeNames.containsKey(m)) mode = m;
    if (_dimensions.containsKey(d)) dimension = d;
    x.text = str(widget.profile['x'], '');
    y.text = str(widget.profile['y'], '');
    z.text = str(widget.profile['z'], '');
  }

  @override
  void dispose() {
    reason.dispose();
    confirm.dispose();
    x.dispose();
    y.dispose();
    z.dispose();
    super.dispose();
  }

  void send() {
    final a = widget.action, r = reason.text.trim();
    final req = <String, dynamic>{
      'action': a,
      'name': widget.name,
      'reason': r,
      'requestedAt': DateTime.now().millisecondsSinceEpoch,
    };
    if (r.isEmpty ||
        r.length > 120 ||
        r.contains(RegExp(r'[\u0000-\u001f\u007f§]'))) {
      setState(() => error = 'أدخل سبباً صالحاً.');
      return;
    }
    if (_dangerActions.contains(a)) {
      if (confirm.text != widget.name) {
        setState(() => error = 'اكتب اسم اللاعب كما يظهر للتأكيد.');
        return;
      }
      req['confirm'] = confirm.text;
    }
    if (a == 'gamemode') req['mode'] = mode;
    if (a == 'teleport') {
      final xx = double.tryParse(x.text),
          yy = double.tryParse(y.text),
          zz = double.tryParse(z.text);
      if (xx == null ||
          yy == null ||
          zz == null ||
          !xx.isFinite ||
          !yy.isFinite ||
          !zz.isFinite ||
          xx.abs() > 29999984 ||
          zz.abs() > 29999984 ||
          yy < -64 ||
          yy > 319) {
        setState(() => error = 'الإحداثيات غير صالحة.');
        return;
      }
      req.addAll({'x': xx, 'y': yy, 'z': zz, 'dimension': dimension});
    }
    if (a == 'clear_slot') {
      req.addAll({
        'slot': widget.slot?['index'],
        'itemId': widget.slot?['id'],
        'amount': widget.slot?['amount'],
      });
    }
    Navigator.pop(context, req);
  }

  @override
  Widget build(BuildContext c) => AlertDialog(
    title: Text(studioActionLabels[widget.action] ?? widget.action),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.name,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          if (widget.action == 'gamemode')
            DropdownButtonFormField<String>(
              initialValue: mode,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'نمط اللعب'),
              items:
                  _modeNames.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value),
                        ),
                      )
                      .toList(),
              onChanged: (v) {
                if (v != null) setState(() => mode = v);
              },
            ),
          if (widget.action == 'teleport') ...[
            DropdownButtonFormField<String>(
              initialValue: dimension,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'العالم'),
              items:
                  _dimensions.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value),
                        ),
                      )
                      .toList(),
              onChanged: (v) {
                if (v != null) setState(() => dimension = v);
              },
            ),
            for (final e in [('X', x), ('Y', y), ('Z', z)])
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextField(
                  controller: e.$2,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: e.$1),
                ),
              ),
            const SizedBox(height: 8),
            const Text(
              'الجسر يرفض النقل إذا كان المكان مسدوداً أو غير محمل. تحقق من موقع الوجهة.',
              style: TextStyle(color: muted, fontSize: 12),
            ),
          ],
          if (_dangerActions.contains(widget.action)) ...[
            Text(
              widget.action == 'reset_xp'
                  ? 'سيتم تصفير خبرة اللعبة.'
                  : widget.action == 'clear_slot'
                  ? 'سيتم حذف محتوى الخانة بعد مقارنة نوع العنصر والعدد الحالي.'
                  : 'سيتم تفريغ المخزون الرئيسي والـHotbar. لا يمس الدروع أو Ender Chest.',
              style: TextStyle(color: accent(c), fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 9),
            TextField(
              controller: confirm,
              decoration: const InputDecoration(
                labelText: 'اكتب اسم اللاعب للتأكيد',
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: reason,
            maxLength: 120,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'سبب الإجراء'),
          ),
          if (error.isNotEmpty) Text(error, style: TextStyle(color: accent(c))),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
      FilledButton(onPressed: send, child: const Text('إرسال الإجراء')),
    ],
  );
}
