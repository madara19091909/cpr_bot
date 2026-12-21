import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

Map<String, dynamic> obj(Object? value) =>
    value is Map ? value.map((k, v) => MapEntry(k.toString(), v)) : {};
List<dynamic> seq(Object? value) =>
    value is List
        ? value.where((x) => x != null).toList()
        : obj(value).values.toList();
String str(Object? x, [String fallback = '—']) =>
    x == null || x.toString().isEmpty ? fallback : x.toString();
String clock(Object? x) {
  if (x is! num || !x.isFinite || x.abs() > 8640000000000000) return '...';
  final t = DateTime.fromMillisecondsSinceEpoch(x.toInt()).toLocal();
  return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

String explain(Object e) {
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'البريد أو كلمة المرور غير صحيحة';
      case 'email-already-in-use':
        return 'هذا البريد مسجل مسبقاً';
      case 'weak-password':
        return 'كلمة المرور قصيرة جداً';
      case 'network-request-failed':
        return 'تعذر الاتصال بالإنترنت';
      case 'invalid-email':
        return 'البريد غير صحيح';
    }
  }
  return e.toString().toLowerCase().contains('permission')
      ? 'ليس لديك صلاحية لهذا الإجراء. تحقق من قواعد Firebase ورتبتك.'
      : 'تعذر إكمال العملية: $e';
}

class Store {
  final auth = FirebaseAuth.instance;
  Stream<DatabaseEvent> get connection =>
      FirebaseDatabase.instance.ref('.info/connected').onValue;
  final root = FirebaseDatabase.instance.ref('cpr');
  DatabaseReference ref(String path) => root.child(path);
  String get uid => auth.currentUser!.uid;
  Future<void> profile(String name) => ref('profiles/$uid').set({'name': name});
  Future<void> send(String name, String text, String? reply) async {
    final id = ref('community').push();
    await id.set({
      'uid': uid,
      'name': name,
      'text': text,
      'at': ServerValue.timestamp,
      if (reply != null) 'replyId': reply,
    });
  }

  Future<void> job(String kind, String text) => ref('jobs').push().set({
    'uid': uid,
    'kind': kind,
    'text': text,
    'state': 'pending',
    'at': ServerValue.timestamp,
  });
}

class LiveConfig extends ChangeNotifier {
  static const defaults = <String, dynamic>{
    'accent_hex': 'E65D65',
    'announcement': '',
    'maintenance': false,
    'community_enabled': true,
  };
  final remote = FirebaseRemoteConfig.instance;
  StreamSubscription<RemoteConfigUpdate>? sub;
  String accent = 'E65D65', announcement = '';
  bool maintenance = false, community = true;
  String status = 'الإعدادات المحلية';
  bool _closed = false;
  String? _rendered;
  void read() {
    if (_closed) return;
    accent = remote.getString('accent_hex');
    announcement = remote.getString('announcement');
    maintenance = remote.getBool('maintenance');
    community = remote.getBool('community_enabled');
    final key = '$accent|$maintenance|$community|$status|$announcement';
    if (_rendered == key) return;
    _rendered = key;
    notifyListeners();
  }

  Future<void> start() async {
    try {
      await remote.setDefaults(defaults);
      await remote.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          minimumFetchInterval: const Duration(hours: 1),
        ),
      );
      if (_closed) return;
      read();
      sub = remote.onConfigUpdated.listen(
        (_) async {
          try {
            await remote.activate();
            status = 'تم استلام الإعدادات';
            read();
          } catch (_) {
            if (_closed) return;
            status = 'تعذر تفعيل التغيير';
            notifyListeners();
          }
        },
        onError: (Object e) {
          if (_closed) return;
          status = 'تعذر الاتصال بالتحديثات';
          notifyListeners();
        },
      );
      await remote.fetchAndActivate();
      status = 'تم الاتصال بالتحديثات';
      read();
    } catch (_) {
      if (_closed) return;
      status = 'تعذر تحميل التحديثات';
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _closed = true;
    sub?.cancel();
    super.dispose();
  }
}
