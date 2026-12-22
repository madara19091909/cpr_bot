import 'rally_model.dart';
import 'world_art.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_database/firebase_database.dart';
import 'kit.dart';
import 'data.dart';
import 'design.dart';
import 'ork.dart';

const _platform = MethodChannel('com.damarcr.damarccrr/phone');
Future<bool> native(String method, [Fields? args]) async {
  try {
    return await _platform.invokeMethod<bool>(method, args) ?? false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

class PhoneSync {
  final subscriptions = <StreamSubscription<DatabaseEvent>>[];
  int lastWidget = 0, players = -1;
  PhoneSync(Store s) {
    final uid = s.uid;
    Set<String>? previousLocks;
    int lastWorldPulse = 0, rallyAt = 0;
    (int, String)? previousRound;
    subscriptions.add(
      s.ref('bankPulse').onValue.listen((e) {
        final p = obj(e.snapshot.value),
            at = units(p['at']),
            n = units(p['online']);
        if (at == 0 || s.auth.currentUser?.uid != uid) return;
        final board = obj(p['worlds']);
        if (at > lastWorldPulse && live(p) && board['api'] == 1) {
          lastWorldPulse = at;
          final current = obj(board['locks']).keys.toSet();
          final before = previousLocks;
          previousLocks = current;
          if (before != null) {
            final changes = [
              for (final d in worldIds)
                if (before.contains(d) != current.contains(d))
                  "${worldNames[d]} ${current.contains(d) ? 'مغلق' : 'مفتوح'}",
            ];
            if (changes.isNotEmpty) {
              native('notify', {
                'channel': 'community',
                'title': 'تغيّر دخول العوالم',
                'label': changes.join(' • '),
              });
            }
          }
        }
        final rb = obj(p['rally']);
        if (live(p) && at > rallyAt && rb['ready'] == true) {
          rallyAt = at;
          final round = RallyRound.parse(rb['round']);
          final before = previousRound;
          previousRound = (round?.id ?? 0, round?.phase ?? '');
          if (before != null &&
              round != null &&
              before != previousRound &&
              (round.phase == 'won' ||
                  (round.phase == 'running' && before.$2 != 'paused'))) {
            native('notify', {
              'channel': 'community',
              'title':
                  round.phase == 'won'
                      ? 'اكتمل تحدّي الفريق'
                      : 'بدأ تحدّي الفريق',
              'label': '${round.plan.name} • افتح ساحة الفريق في النادي',
            });
          }
        }
        if (n != players || at - lastWidget >= 60000) {
          lastWidget = at;
          players = n;
          native('pulse', {'at': at, 'online': n});
        }
      }, onError: (_) {}),
    );
    void notice(String path, String channel, String title, String label) {
      String? seen;
      subscriptions.add(
        s.ref(path).orderByKey().limitToLast(1).onValue.listen((event) {
          final rows = newest(event.snapshot.value);
          final latest = rows.isEmpty ? '' : rows.first.key;
          if (s.auth.currentUser?.uid != uid) return;
          if (seen != null &&
              latest.isNotEmpty &&
              seen != latest &&
              (DateTime.now().millisecondsSinceEpoch -
                          units(obj(rows.first.value)['at']))
                      .abs() <
                  120000) {
            native('notify', {
              'channel': channel,
              'title': title,
              'label': label,
            });
          }
          seen = latest;
        }, onError: (_) {}),
      );
    }

    notice(
      'orkHistory/$uid',
      'wallet',
      'محفظة أورك',
      'عندك حركة جديدة. راجع سجل المحفظة.',
    );
    notice(
      'events',
      'community',
      'فعالية جديدة',
      'افتح النادي لمراجعة موعد الفعالية.',
    );
    notice('polls', 'community', 'تصويت جديد', 'شارك برأيك في النادي.');
    notice('badges/$uid', 'awards', 'تهانينا', 'وصلك وسام جديد في ملفك.');
  }
  void dispose() {
    for (final v in subscriptions) {
      v.cancel();
    }
    native('reset');
  }
}

class PhonePrefs extends StatefulWidget {
  const PhonePrefs({super.key});
  @override
  State<PhonePrefs> createState() => _Prefs();
}

class _Prefs extends State<PhonePrefs> with WidgetsBindingObserver {
  bool? enabled;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> load() async {
    final v = await native('state');
    if (mounted) setState(() => enabled = v);
  }

  @override
  Widget build(BuildContext c) => ListView(
    padding: inset,
    children: [
      BannerPanel(
        child: Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('تنبيهات الهاتف', style: strong),
                  SizedBox(height: 7),
                  Text(
                    'توصلك أثناء تشغيل التطبيق، بدون إظهار رصيدك على شاشة القفل.',
                    style: TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 20),
            Icon(
              enabled == true
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_off_outlined,
              size: 36,
              color: white,
            ),
          ],
        ),
      ),
      gap,
      Panel([
        SwitchListTile(
          title: const Text('تفعيل الإشعارات'),
          value: enabled == true,
          onChanged:
              enabled == null
                  ? null
                  : (v) async {
                    await native('switch', {'yes': v});
                    await load();
                  },
        ),
        Entry(
          Icons.tune_rounded,
          'إعدادات النظام',
          detail: 'تنبيهات التحديات ضمن المجتمع، وياها الأوسمة والمحفظة',
          onTap: () => native('settings'),
        ),
      ]),
      gap,
      const Panel([
        Entry(
          Icons.widgets_outlined,
          'ويدجت DAMAR',
          detail:
              'اضغط مطوّلاً على شاشة أندرويد الرئيسية، اختر الأدوات وأضف DAMAR. يعرض آخر عدد وصل من الجسر ووقت المزامنة. اضغط عليه لفتح التطبيق.',
        ),
      ]),
    ],
  );
}
