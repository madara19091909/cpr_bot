import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_database/firebase_database.dart';
import 'data.dart';
import 'design.dart';
import 'profile.dart';
import 'kit.dart';
import 'member.dart';

class ChatPage extends StatefulWidget {
  final Store store;
  final String name;
  final bool admin, enabled;
  const ChatPage({
    super.key,
    required this.store,
    required this.name,
    required this.admin,
    required this.enabled,
  });
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final input = TextEditingController(), scroll = ScrollController();
  bool game = false, loading = true;
  String? replyId, replyText, error;
  final messages = <String, Fields>{},
      failed = <String, Fields>{},
      sending = <String, Fields>{};
  final subscriptions = <StreamSubscription<DatabaseEvent>>[];
  int limit = 60, version = 0;
  String gameDraft = '', chatDraft = '';
  @override
  void initState() {
    super.initState();
    listen();
  }

  void listen() {
    final v = ++version;
    for (final sub in subscriptions) {
      sub.cancel();
    }
    subscriptions.clear();
    messages.clear();
    error = null;
    loading = true;
    final q = widget.store
        .ref(game ? 'gameChat' : 'community')
        .orderByKey()
        .limitToLast(limit);
    void problem(Object e) {
      if (mounted && v == version) {
        setState(() {
          error = explain(e);
          loading = false;
        });
      }
    }

    void change(DatabaseEvent e) {
      if (!mounted || v != version) return;
      final id = e.snapshot.key;
      if (id == null) return;
      setState(() {
        if (e.type == DatabaseEventType.childRemoved) {
          messages.remove(id);
        } else {
          messages[id] = obj(e.snapshot.value);
          loading = false;
        }
      });
    }

    for (final stream in [q.onChildAdded, q.onChildChanged, q.onChildRemoved]) {
      subscriptions.add(stream.listen(change, onError: problem));
    }
    q.once().then((_) {
      if (mounted && v == version) setState(() => loading = false);
    }, onError: problem);
  }

  @override
  void dispose() {
    for (final sub in subscriptions) {
      sub.cancel();
    }
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void toggle(bool next) {
    if (game == next) return;
    if (game) {
      gameDraft = input.text;
    } else {
      chatDraft = input.text;
    }
    setState(() {
      game = next;
      replyId = null;
      replyText = null;
      limit = 60;
      input.text = game ? gameDraft : chatDraft;
      listen();
    });
  }

  Future<void> submit(String id, Fields body) async {
    if (sending.containsKey(id) || !widget.enabled) return;
    setState(() {
      failed.remove(id);
      sending[id] = body;
    });
    try {
      await widget.store.ref('community/$id').set({
        ...body,
        'at': ServerValue.timestamp,
      });
    } catch (e) {
      if (mounted) {
        failed[id] = body;
        toast(context, explain(e));
      }
    } finally {
      if (mounted) setState(() => sending.remove(id));
    }
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty ||
        text.length > 500 ||
        (game ? !widget.admin : !widget.enabled)) {
      return;
    }
    if (!game && sending.length + failed.length >= 12) {
      toast(context, 'راجع الرسائل المعلقة أولاً');
      return;
    }
    final reply = replyId;
    setState(() {
      input.clear();
      replyId = null;
      replyText = null;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
    if (game) {
      try {
        await widget.store.job('chat', text);
        if (mounted) toast(context, 'أضيفت الرسالة لطابور السيرفر');
      } catch (e) {
        if (mounted) {
          if (game && input.text.isEmpty) {
            input.text = text;
          } else {
            gameDraft = text;
          }
          toast(context, explain(e));
        }
      }
    } else {
      await submit(widget.store.ref('community').push().key!, {
        'uid': widget.store.uid,
        'name': widget.name,
        'text': text,
        'at': DateTime.now().millisecondsSinceEpoch,
        if (reply != null) 'replyId': reply,
      });
    }
  }

  Future<void> menu(String id, Map<String, dynamic> m) async {
    if (game) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: panel,
      builder:
          (c) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 12),
                ListTile(
                  leading: const Icon(Icons.copy_outlined),
                  title: const Text('نسخ النص'),
                  onTap: () => Navigator.pop(c, 'copy'),
                ),
                ListTile(
                  leading: const Icon(Icons.reply),
                  title: const Text('رد على الرسالة'),
                  onTap: () => Navigator.pop(c, 'reply'),
                ),
                ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  title: const Text('إبلاغ'),
                  onTap: () => Navigator.pop(c, 'report'),
                ),
                if (widget.admin)
                  ListTile(
                    leading: const Icon(Icons.delete_outline, color: crimson),
                    title: const Text('حذف الرسالة'),
                    onTap: () => Navigator.pop(c, 'delete'),
                  ),
              ],
            ),
          ),
    );
    if (!mounted || action == null) return;
    try {
      if (action == 'copy') {
        await Clipboard.setData(ClipboardData(text: str(m['text'], '')));
        if (mounted) toast(context, 'تم نسخ النص');
      } else if (action == 'reply') {
        setState(() {
          replyId = id;
          replyText = str(m['text']);
        });
      } else if (action == 'report') {
        await widget.store.ref('reports/$id/${widget.store.uid}').set(true);
        if (mounted) toast(context, 'تم إرسال البلاغ');
      } else if (action == 'delete') {
        final ok = await showDialog<bool>(
          context: context,
          builder:
              (c) => AlertDialog(
                title: const Text('حذف الرسالة؟'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('إلغاء'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('حذف'),
                  ),
                ],
              ),
        );
        if (ok == true) {
          await widget.store.ref('community/$id').remove();
        }
      }
    } catch (e) {
      if (mounted) toast(context, explain(e));
    }
  }

  Widget bubble(String id, Fields m) {
    final uid = str(m['uid'], ''),
        name = str(m['name']),
        mine = !game && uid == widget.store.uid;
    final waiting = !game && sending.containsKey(id),
        retry = !game && failed.containsKey(id);
    final side = mine ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    void profile() {
      if (!game) showMember(context, widget.store, uid, name);
    }

    return Padding(
      key: ValueKey(id),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        textDirection: mine ? TextDirection.ltr : TextDirection.rtl,
        children: [
          if (!game && !mine) ...[
            InkWell(
              onTap: profile,
              child: MemberAvatar(
                store: widget.store,
                uid: uid,
                name: name,
                size: 32,
              ),
            ),
            const SizedBox(width: 7),
          ],
          Flexible(
            child: GestureDetector(
              onLongPress: game || retry || waiting ? null : () => menu(id, m),
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * .76,
                ),
                decoration: BoxDecoration(
                  color: mine ? const Color(0xff392024) : panel,
                  borderRadius: BorderRadius.only(
                    topRight: const Radius.circular(18),
                    topLeft: const Radius.circular(18),
                    bottomLeft: Radius.circular(mine ? 4 : 18),
                    bottomRight: Radius.circular(mine ? 18 : 4),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(13, 8, 13, 7),
                child: Column(
                  crossAxisAlignment: side,
                  children: [
                    if (!mine)
                      GestureDetector(
                        onTap: profile,
                        child: Text(
                          name,
                          style: TextStyle(
                            color: accent(context),
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    if (m['replyId'] != null)
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          border: Border(
                            right: BorderSide(color: crimson, width: 2),
                          ),
                          color: Colors.black26,
                        ),
                        child: Text(
                          str(
                            messages[m['replyId']]?['text'],
                            'رد على رسالة سابقة',
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: soft,
                        ),
                      ),
                    Text(
                      str(m['text']),
                      style: const TextStyle(fontSize: 15, height: 1.55),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(clock(m['at']), style: soft),
                        if (mine) ...[
                          const SizedBox(width: 5),
                          Icon(
                            retry
                                ? Icons.error_outline
                                : waiting
                                ? Icons.schedule
                                : Icons.done,
                            size: 14,
                            color: retry ? crimson : muted,
                          ),
                        ],
                      ],
                    ),
                    if (retry)
                      Wrap(
                        children: [
                          TextButton(
                            onPressed: () => submit(id, m),
                            child: const Text('إعادة الإرسال'),
                          ),
                          TextButton(
                            onPressed: () => setState(() => failed.remove(id)),
                            child: const Text('تجاهل'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final rows = {if (!game) ...sending, ...messages, if (!game) ...failed};
    final ids = rows.keys.toList()..sort((a, b) => b.compareTo(a));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
          child: Tile(
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                for (final v in [false, true])
                  Expanded(
                    child: InkWell(
                      onTap: () => toggle(v),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color:
                              game == v
                                  ? accent(c).withValues(alpha: .14)
                                  : Colors.transparent,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Text(
                          v ? 'دردشة اللعبة' : 'الدردشة العامة',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: game == v ? accent(c) : muted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child:
              error != null
                  ? Blank(
                    icon: Icons.wifi_off,
                    title: 'تعذر قراءة الرسائل',
                    detail: error!,
                    action: TextButton(
                      onPressed: () => setState(listen),
                      child: const Text('إعادة المحاولة'),
                    ),
                  )
                  : ids.isEmpty
                  ? loading
                      ? const Center(child: CircularProgressIndicator())
                      : Blank(
                        icon: Icons.forum_outlined,
                        title: 'بداية المحادثة',
                        detail:
                            game
                                ? 'لا توجد رسائل واردة من اللعبة.'
                                : 'لا توجد رسائل بعد. ابدأ الحديث!',
                      )
                  : ListView.builder(
                    key: PageStorageKey(game),
                    controller: scroll,
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(13, 8, 13, 12),
                    itemCount: ids.length + 1,
                    itemBuilder: (c, i) {
                      if (i == ids.length) {
                        return messages.length < limit || limit >= 600
                            ? const SizedBox.shrink()
                            : TextButton(
                              onPressed:
                                  () => setState(() {
                                    limit += 60;
                                    listen();
                                  }),
                              child: const Text('رسائل أقدم'),
                            );
                      }
                      return bubble(ids[i], rows[ids[i]]!);
                    },
                  ),
        ),
        if (replyId != null)
          ListTile(
            dense: true,
            leading: const Icon(Icons.reply),
            title: Text(
              replyText ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              onPressed:
                  () => setState(() {
                    replyId = null;
                    replyText = null;
                  }),
              icon: const Icon(Icons.close),
            ),
          ),
        if (game ? !widget.admin : !widget.enabled)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              game ? 'دردشة اللعبة • للقراءة فقط' : 'المراسلة متوقفة حالياً',
              style: soft,
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 3, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 500,
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: game ? 'إرسال إلى السيرفر' : 'اكتب رسالة…',
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                IconButton.filled(
                  onPressed: send,
                  tooltip: 'إرسال',
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
