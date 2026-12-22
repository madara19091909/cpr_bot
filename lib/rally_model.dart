import 'data.dart';
import 'kit.dart';
import 'ork.dart' show units;

typedef Plan =
    ({String name, List<String> tasks, List<int> targets, String story});
const plans = <String, Plan>{
  'beacon': (
    name: 'منارة الساحل',
    tasks: ['stone', 'wood', 'ore'],
    targets: [120, 48, 20],
    story: 'من أساس الصخرة إلى ضوء المنارة.',
  ),
  'keep': (
    name: 'حصن الفجر',
    tasks: ['stone', 'ore', 'guard'],
    targets: [160, 24, 12],
    story: 'شيّدوا الأسوار واحموا طريق القلعة.',
  ),
  'mill': (
    name: 'طاحونة الوادي',
    tasks: ['harvest', 'wood', 'stone'],
    targets: [72, 36, 80],
    story: 'وقت الحصاد. جمّعوا مؤونة القرية.',
  ),
};
typedef Goal = ({String name, String texture, String detail});
const goals = <String, Goal>{
  'stone': (
    name: 'حفر الحجر',
    texture: 'stone',
    detail: 'اكسر حجراً أو ديب سلايت أو توف أو غرانيت أو ديوريت أو أنديسايت.',
  ),
  'wood': (
    name: 'جمع الخشب',
    texture: 'oak_log',
    detail:
        'اقطع جذوع الأشجار غير المقشّرة أو سيقان فطريات النذر. تجنّب أبنية الآخرين.',
  ),
  'ore': (
    name: 'استخراج الخامات',
    texture: 'diamond_ore',
    detail:
        'احفر بلوكات خام الفحم أو الحديد أو النحاس أو الذهب أو اللازورد أو الريدستون أو الزمرد أو الألماس أو كوارتز النذر أو الحطام القديم.',
  ),
  'guard': (
    name: 'صدّ الوحوش',
    texture: 'iron_sword',
    detail:
        'اهزم وحوشاً مثل الزومبي والسكلتون والكريبر والعنكبوت. لازم تنسب اللعبة الضربة الأخيرة إلك. لا تُحسب الحيوانات أو اللاعبون.',
  ),
  'harvest': (
    name: 'حصاد المزرعة',
    texture: 'wheat',
    detail: 'اكسر قمحاً أو جزراً أو بطاطا ناضجة بالكامل. أعد الزراعة بعدك.',
  ),
};
const phases = {
  'scheduled': 'مجدولة',
  'running': 'جارية',
  'paused': 'متوقفة مؤقتاً',
  'ended': 'انتهى الوقت',
  'won': 'اكتملت',
  'cancelled': 'ملغاة',
};
String minutesLabel(int m) {
  if (m < 60) return '$m د';
  return '${m ~/ 60} س${m % 60 == 0 ? '' : ' ${m % 60} د'}';
}

class RallyRound {
  final Fields raw;
  final String kind, phase;
  final int id;
  final List<int> targets, counts;
  RallyRound._(
    this.raw,
    this.kind,
    this.phase,
    this.id,
    this.targets,
    this.counts,
  );
  Plan get plan => plans[kind]!;
  bool get open => const {'running', 'scheduled', 'paused'}.contains(phase);
  int get percent => units(raw['percent']).clamp(0, 100);
  int get people => units(raw['players']).clamp(0, 32);
  int get done =>
      [
        for (int i = 0; i < 3; i++)
          if (counts[i] == targets[i]) i,
      ].length;
  int get start => units(raw['start']);
  int get until => units(raw['until']);
  List<Fields> get ranking =>
      seq(
        raw['ranking'],
      ).take(32).map(obj).where((x) => x['name'] is String).toList();
  int left(int now) =>
      phase == 'paused'
          ? units(raw['left'])
          : (phase == 'scheduled' ? start : until) - now;
  String timing(int now) {
    if (!open) return phases[phase]!;
    final ms = left(now);
    if (ms <= 0) return 'بانتظار الجسر';
    final remaining = minutesLabel((ms / 60000).ceil());
    if (phase == 'scheduled') return 'تبدأ بعد $remaining';
    if (phase == 'paused') return 'متوقفة • $remaining';
    return 'باقي $remaining';
  }

  static RallyRound? parse(Object? value) {
    final x = obj(value),
        id = units(x['id']),
        k = str(x['kind'], ''),
        phase = str(x['phase'], '');
    final targets = seq(x['goals']).map(units).toList(),
        counts = seq(x['counts']).map(units).toList();
    if (id < 1 ||
        !plans.containsKey(k) ||
        !phases.containsKey(phase) ||
        targets.length != 3 ||
        counts.length != 3) {
      return null;
    }
    for (var i = 0; i < 3; i++) {
      if (targets[i] <= 0 ||
          targets[i] > 5000 ||
          counts[i] < 0 ||
          counts[i] > targets[i]) {
        return null;
      }
    }
    return RallyRound._(x, k, phase, id, targets, counts);
  }
}

// A call is an ordinary public chat message. It never registers a player or
// gives them points. Its only action is opening a round inside this app.
String crewText(RallyRound r, int choice) =>
    '🚩 ${r.plan.name} #${r.id}\n${choice < 0 ? 'انسحبت من التنسيق' : 'أساعد في ${goals[r.plan.tasks[choice]]!.name}'}';
int? callNumber(String text) {
  if (!text.startsWith('🚩 ')) return null;
  for (final plan in plans.values) {
    final start = '🚩 ${plan.name} #';
    if (!text.startsWith(start)) continue;
    final parts = text.substring(start.length).split('\n');
    if (parts.length != 2 ||
        !RegExp(r'^[1-9][0-9]{0,12}$').hasMatch(parts.first)) {
      return null;
    }
    if (plan.tasks.any(
      (task) => parts.last == 'أساعد في ${goals[task]!.name}',
    )) {
      return int.tryParse(parts.first);
    }
  }
  return null;
}

typedef CrewSlot = ({String uid, String name, int choice, int at});
List<CrewSlot> crewFrom(Fields messages, RallyRound r, int now) {
  final latest = <String, CrewSlot>{};
  final validText = {for (int i = -1; i < 3; i++) crewText(r, i): i};
  for (final e in newest(messages).take(50)) {
    final row = obj(e.value),
        uid = str(row['uid'], ''),
        at = units(row['at']),
        i = validText[row['text']];
    if (uid.isEmpty ||
        i == null ||
        at > now + 5000 ||
        now - at >= 1800000 ||
        (latest[uid]?.at ?? -1) >= at) {
      continue;
    }
    latest[uid] = (uid: uid, name: str(row['name'], 'عضو'), choice: i, at: at);
  }
  return latest.values.where((e) => e.choice >= 0).toList()
    ..sort((a, b) => b.at.compareTo(a.at));
}
