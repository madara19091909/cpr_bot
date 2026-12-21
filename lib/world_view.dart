import 'package:flutter/material.dart';
import 'data.dart';
import 'design.dart';
import 'events.dart';
import 'kit.dart';
import 'ork.dart' show units;
import 'world_art.dart';

// The server verifies the same list and the maximum level independently.
const buffs = <String, (String, IconData, int)>{
  'speed': ('السرعة', Icons.bolt_rounded, 3),
  'haste': ('سرعة الحفر', Icons.hardware_rounded, 3),
  'jump_boost': ('القفز', Icons.keyboard_double_arrow_up_rounded, 3),
  'strength': ('القوة', Icons.fitness_center_rounded, 2),
  'regeneration': ('التجدد', Icons.favorite_rounded, 2),
  'resistance': ('المقاومة', Icons.shield_outlined, 2),
  'night_vision': ('الرؤية الليلية', Icons.visibility_outlined, 1),
  'water_breathing': ('التنفس بالماء', Icons.water_rounded, 1),
  'fire_resistance': ('مقاومة النار', Icons.local_fire_department_outlined, 1),
  'slow_falling': ('السقوط البطيء', Icons.paragliding, 1),
  'invisibility': ('الاختفاء', Icons.visibility_off_outlined, 1),
  'conduit_power': ('قوة القناة', Icons.waves, 1),
};
String targetLabel(Fields r) =>
    r['target'] == 'player'
        ? str(r['name'])
        : worldNames[r['target']] ?? 'الكل';
String whenEnds(Fields rule, {bool gate = false}) {
  final at = units(rule['until']);
  if (at == 0) return gate ? 'حتى تفتحه الإدارة' : 'حتى الإيقاف';
  final minutes = ((at - DateTime.now().millisecondsSinceEpoch) / 60000).ceil();
  if (minutes <= 0) return 'بانتظار تحديث الجسر';
  return '${gate ? 'يفتح' : 'ينتهي'} ${minutes <= 60 ? 'خلال $minutes د' : dateTimeLabel(at)}';
}

String site(Fields h) => '\u2066${h['x']}   ${h['y']}   ${h['z']}\u2069';
List<Fields> rules(Fields board) =>
    seq(board['effects']).map(obj).toList(growable: false);

class BuffLine extends StatelessWidget {
  final Fields effect;
  final VoidCallback? stop;
  const BuffLine(this.effect, {this.stop, super.key});
  @override
  Widget build(BuildContext c) {
    final info = buffs[effect['fx']];
    return ListTile(
      contentPadding: const EdgeInsetsDirectional.only(start: 10, end: 4),
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: raised,
        child: Icon(info?.$2 ?? Icons.auto_awesome, color: accent(c), size: 19),
      ),
      title: Text(
        '${info?.$1 ?? str(effect['fx'])}  ${effect['level']}',
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
      ),
      subtitle: Text(
        '${targetLabel(effect)}  •  ${whenEnds(effect)}',
        style: soft,
      ),
      trailing:
          stop == null
              ? null
              : IconButton(
                tooltip: 'إيقاف التأثير',
                onPressed: stop,
                icon: const Icon(Icons.stop_circle_outlined, color: crimson),
              ),
    );
  }
}

class WorldDeck extends StatelessWidget {
  final Fields board;
  final String selected;
  final ValueChanged<String> choose;
  final bool fresh;
  const WorldDeck(
    this.board,
    this.selected,
    this.choose, {
    required this.fresh,
    super.key,
  });
  @override
  Widget build(BuildContext c) {
    final locks = obj(board['locks']), counts = obj(board['counts']);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final d in worldIds) ...[
          if (d != worldIds.first) const SizedBox(width: 7),
          Expanded(
            child: Semantics(
              button: true,
              selected: d == selected,
              child: Material(
                color: panel,
                borderRadius: radius,
                child: InkWell(
                  key: ValueKey('world-$d'),
                  borderRadius: radius,
                  onTap: () => choose(d),
                  child: Container(
                    foregroundDecoration: BoxDecoration(
                      borderRadius: radius,
                      border: Border.all(
                        color: selected == d ? accent(c) : line,
                        width: selected == d ? 1.8 : .7,
                      ),
                    ),
                    child: Panorama(
                      d,
                      miniature: true,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(4, 9, 4, 11),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xbe0b0c11),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.person_rounded, size: 13),
                                    const SizedBox(width: 3),
                                    Text(
                                      fresh ? str(counts[d], '0') : '—',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 43),
                            Text(
                              worldLabels[d]!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  !fresh
                                      ? Icons.schedule_rounded
                                      : locks[d] != null
                                      ? Icons.lock_rounded
                                      : Icons.lock_open_rounded,
                                  size: 12,
                                  color:
                                      locks[d] != null && fresh
                                          ? crimson
                                          : muted,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    !fresh
                                        ? 'غير مؤكّد'
                                        : locks[d] != null
                                        ? 'مغلق'
                                        : 'مفتوح',
                                    textAlign: TextAlign.center,
                                    style: soft.copyWith(
                                      fontSize: 11,
                                      color:
                                          locks[d] != null && fresh
                                              ? crimson
                                              : muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class TravelNotice extends StatelessWidget {
  final String dim;
  final Fields board;
  final bool fresh;
  const TravelNotice(this.dim, this.board, this.fresh, {super.key});
  @override
  Widget build(BuildContext c) {
    final lock = obj(obj(board['locks'])[dim]);
    final active =
        rules(
          board,
        ).where((e) => e['target'] == dim || e['target'] == 'all').toList();
    if (!fresh) {
      return Tile(
        child: Text(
          board['api'] == 1
              ? 'الجسر غير متصل. الحالة الحالية غير مؤكّدة.'
              : 'بانتظار بيانات العوالم من الجسر 1.0.8',
          style: soft,
        ),
      );
    }
    return Panel([
      if (lock.isNotEmpty)
        Entry(
          Icons.lock_clock_outlined,
          str(lock['reason'], 'العالم مغلق'),
          detail: whenEnds(lock, gate: true),
        ),
      if (board['delayed'] == true)
        const Entry(
          Icons.warning_amber_rounded,
          'تعذّر تنفيذ بعض قواعد السيرفر',
          detail: 'الإدارة تگدر تراجع السبب من لوحة العوالم.',
        ),
      if (active.isNotEmpty) ...[
        for (final r in active) BuffLine(r),
      ] else if (lock.isEmpty)
        Entry(
          Icons.check_circle_outline_rounded,
          '${worldNames[dim]} مفتوح',
          detail: 'ماكو تأثيرات عامة مفعّلة هنا.',
        ),
    ]);
  }
}
