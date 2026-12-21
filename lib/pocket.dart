import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data.dart';
import 'design.dart';
import 'kit.dart';

// Account-specific, app-private, excluded from Android backup. Never sync waypoints.
class Pocket extends ChangeNotifier {
  static const bridge = MethodChannel('com.damarcr.damarccrr/phone');
  static final _cache = Expando<Pocket>();
  static Pocket of(Store s) {
    final old = _cache[s];
    if (old != null && old.uid == s.uid) return old;
    return _cache[s] = Pocket(s.uid);
  }

  Pocket(this.uid, {Directory? folder}) {
    _tail = _load(folder);
  }
  final String uid;
  File? _file;
  bool loaded = false;
  bool get available => _file != null && loaded;
  late Future<void> _tail;
  Future<void> get ready => _tail;
  Fields _data = {};
  List<String> list(String name) =>
      seq(_data[name]).whereType<String>().toList();
  List<Fields> entries(String name) =>
      seq(_data[name]).whereType<Map>().map(obj).toList();
  bool contains(String key, String id) => list(key).contains(id);
  Future<void> _load(Directory? folder) async {
    try {
      final dir =
          folder ??
          Directory(
            (await bridge
                .invokeMethod<String>('localDirectory')
                .timeout(const Duration(seconds: 6)))!,
          );
      final key = base64Url.encode(utf8.encode(uid));
      final file = File('${dir.path}/damar-$key.json');
      if (await file.exists()) {
        final raw = jsonDecode(await file.readAsString());
        if (raw is! Map) throw const FormatException();
        _data = obj(raw);
      }
      _file = file;
    } catch (_) {
      _file = null;
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> edit(void Function(Fields next) change) {
    final result = _tail.then((_) async {
      final f = _file;
      if (f == null) {
        throw const FileSystemException('local storage unavailable');
      }
      final next = {..._data};
      change(next);
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(next), flush: true);
      await tmp.rename(f.path);
      _data = next;
      notifyListeners();
    });
    _tail = result.catchError((Object _) {});
    return result;
  }

  Future<void> toggle(String group, String key) => edit((data) {
    final items = list(group);
    if (!items.remove(key)) {
      if (items.length >= 150) {
        throw const FormatException('وصلت للحد، احذف واحداً أولاً');
      }
      items.insert(0, key);
    }
    data[group] = items;
  });
}

Future<void> localSave(BuildContext c, Future<void> task, [String? ok]) async {
  try {
    await task;
    if (c.mounted && ok != null) toast(c, ok);
  } catch (e) {
    if (c.mounted) {
      toast(
        c,
        e is FormatException
            ? e.message
            : 'تعذّر الحفظ على الجهاز. تأكد من المساحة وتحديث أندرويد للتطبيق.',
      );
    }
  }
}
