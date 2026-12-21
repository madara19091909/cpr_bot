import 'dart:async';
import 'dart:typed_data';
import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:image_picker/image_picker.dart';
import 'data.dart';
import 'design.dart';

// Only a small, optional avatar is shared with signed-in community members.
// No email, camera, real-world location or device identifiers are published.
class MemberAvatar extends StatefulWidget {
  final Store store;
  final String uid, name;
  final double size;
  const MemberAvatar({
    super.key,
    required this.store,
    required this.uid,
    required this.name,
    this.size = 36,
  });
  @override
  State<MemberAvatar> createState() => _MemberAvatarState();
}

// All visible copies of the same avatar share the subscription and
// decoded bytes. The last view releases its listener immediately.
class _AvatarFeed {
  final image = ValueNotifier<Uint8List?>(null);
  int users = 0;
  late final StreamSubscription<DatabaseEvent> subscription;
  _AvatarFeed(Store store, String id) {
    subscription = store.ref('avatars/$id').onValue.listen((event) {
      final value = event.snapshot.value;
      if (value is! String || value.isEmpty || value.length > 120000) {
        image.value = null;
        return;
      }
      try {
        image.value = decodeAvatar(value);
      } on FormatException {
        image.value = null;
      }
    }, onError: (Object _) => image.value = null);
  }
  void dispose() {
    subscription.cancel();
    image.dispose();
  }
}

class _MemberAvatarState extends State<MemberAvatar> {
  static final _feeds = <(Store, String), _AvatarFeed>{};
  _AvatarFeed? feed;
  void bind() {
    if (widget.uid.isEmpty) return;
    feed = _feeds.putIfAbsent((
      widget.store,
      widget.uid,
    ), () => _AvatarFeed(widget.store, widget.uid));
    feed!.users++;
  }

  void release(MemberAvatar owner) {
    final current = feed;
    feed = null;
    if (current != null && --current.users == 0) {
      _feeds.remove((owner.store, owner.uid));
      current.dispose();
    }
  }

  @override
  void initState() {
    super.initState();
    bind();
  }

  @override
  void didUpdateWidget(covariant MemberAvatar old) {
    super.didUpdateWidget(old);
    if (widget.store != old.store || widget.uid != old.uid) {
      release(old);
      bind();
    }
  }

  @override
  void dispose() {
    release(widget);
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final name = widget.name.trim();
    final fallback = ColoredBox(
      color: const Color(0xff3a242c),
      child: Center(
        child:
            name.isEmpty
                ? Icon(
                  Icons.person_outline,
                  color: white,
                  size: widget.size * .55,
                )
                : Text(
                  name.characters.first.toUpperCase(),
                  style: TextStyle(
                    height: 1.3,
                    color: accent(c),
                    fontSize: widget.size * .43,
                    fontWeight: FontWeight.bold,
                  ),
                ),
      ),
    );
    return ClipOval(
      child: SizedBox.square(
        dimension: widget.size,
        child:
            feed == null
                ? fallback
                : ValueListenableBuilder<Uint8List?>(
                  valueListenable: feed!.image,
                  builder:
                      (c, bytes, _) =>
                          bytes == null
                              ? fallback
                              : Image.memory(
                                bytes,
                                fit: BoxFit.cover,
                                cacheWidth: 144,
                                cacheHeight: 144,
                                errorBuilder: (_, __, ___) => fallback,
                              ),
                ),
      ),
    );
  }
}

class AvatarEditor extends StatefulWidget {
  final Store store;
  final String name;
  const AvatarEditor({super.key, required this.store, required this.name});
  @override
  State<AvatarEditor> createState() => _AvatarEditorState();
}

class _AvatarEditorState extends State<AvatarEditor> {
  bool busy = false;
  Future<void> choose() async {
    if (busy) return;
    setState(() => busy = true);
    ui.Codec? codec;
    ui.Image? image;
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 144,
        maxHeight: 144,
        imageQuality: 80,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 1000000) throw Exception('اختر صورة أصغر.');
      // Re-encode the image to discard original metadata and bound its size.
      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 144,
        targetHeight: 144,
      );
      image = (await codec.getNextFrame()).image;
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw Exception('تعذر قراءة الصورة.');
      final payload = base64Encode(
        png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
      );
      if (payload.length > 120000) {
        throw Exception('الصورة كبيرة. اختر رمزاً أبسط.');
      }
      if (!mounted) return;
      final confirm = await showDialog<bool>(
        context: context,
        builder:
            (c) => AlertDialog(
              title: const Text('نشر الصورة؟'),
              content: const Text(
                'ستظهر الصورة لأعضاء المجتمع. يفضّل استعمال رمز أو صورة من اللعبة بدون معلومات شخصية.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('حفظ'),
                ),
              ],
            ),
      );
      if (confirm != true || !mounted) return;
      await widget.store.ref('avatars/${widget.store.uid}').set(payload);
      if (mounted) toast(context, 'تم حفظ الصورة');
    } catch (e) {
      if (mounted) toast(context, explain(e));
    } finally {
      image?.dispose();
      codec?.dispose();
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> remove() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.store.ref('avatars/${widget.store.uid}').remove();
      if (mounted) toast(context, 'تم حذف الصورة');
    } catch (e) {
      if (mounted) toast(context, explain(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => Column(
    children: [
      MemberAvatar(
        store: widget.store,
        uid: widget.store.uid,
        name: widget.name,
        size: 80,
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          OutlinedButton.icon(
            onPressed: busy ? null : choose,
            icon: const Icon(Icons.image_outlined),
            label: const Text('تغيير الصورة'),
          ),
          TextButton(
            onPressed: busy ? null : remove,
            child: const Text('حذف الصورة'),
          ),
        ],
      ),
      if (busy) const LinearProgressIndicator(),
    ],
  );
}

final _thumbs = <String, Uint8List>{};
Uint8List decodeAvatar(String data) {
  final bytes = _thumbs.remove(data) ?? base64Decode(data);
  if (_thumbs.length >= 24) _thumbs.remove(_thumbs.keys.first);
  return _thumbs[data] = bytes;
}
