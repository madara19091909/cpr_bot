import 'rally_model.dart';
import 'rally.dart';
import 'journeys.dart';
import 'pocket.dart';
import 'dart:collection';
import 'navigation.dart';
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
  final LiveConfig? config;
  const ChatPage({
    super.key,
    required this.store,
    required this.name,
    required this.admin,
    required this.enabled,
    this.config,
  });
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final input = TextEditingController(), scroll = ScrollController();
  bool game = false, loading = true;
  String? replyId, replyText, error;
  final messages = SplayTreeMap<String, Fields>((a, b) => b.compareTo(a));
  final failed = <String, Fields>{}, sending = <String, Fields>{};
  final subscriptions = <StreamSubscription<DatabaseEvent>>[];
  int limit = 60, version = 0;
  String gameDraft = '', chatDraft = '';
  final search = TextEditingController();
  final focus = FocusNode();
  final jump = ValueNotifier(false);
  bool searching = false, active = true;
  int unseen = 0;
  String term = '';
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    active = TickerMode.of(context);
  }

  void watchPosition() {
    if (!scroll.hasClients || scroll.positions.length != 1) return;
    final away = scroll.offset > 190;
    if (!away) unseen = 0;
    jump.value = away;
  }

  void latest() {
    if (!scroll.hasClients || scroll.positions.length != 1) return;
    if (MediaQuery.disableAnimationsOf(context) || scroll.offset > 2000) {
      scroll.jumpTo(0);
    } else {
      scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  void resetSearch() {
    searching = false;
    term = '';
    search.clear();
  }

  void relayout() {
    if (active && mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    scroll.addListener(watchPosition);
    listen();
  }

  void listen({bool expanding = false}) {
    final v = ++version;
    for (final sub in subscriptions) {
      sub.cancel();
    }
    subscriptions.clear();
    if (!expanding) messages.clear();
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
      if (e.type == DatabaseEventType.childRemoved) {
        messages.remove(id);
      } else {
        if (!loading &&
            jump.value &&
            !searching &&
            e.type == DatabaseEventType.childAdded &&
            messages.isNotEmpty &&
            id.compareTo(messages.firstKey()!) > 0 &&
            !sending.containsKey(id)) {
          unseen++;
        }
        messages[id] = obj(e.snapshot.value);
      }
      relayout();
    }

    for (final stream in [q.onChildAdded, q.onChildChanged, q.onChildRemoved]) {
      subscriptions.add(stream.listen(change, onError: problem));
    }
    q.once().then((snapshot) {
      if (!mounted || v != version) return;
      if (expanding) {
        final ids = snapshot.snapshot.children.map((e) => e.key).toSet();
        messages.removeWhere((key, _) => !ids.contains(key));
      }
      loading = false;
      relayout();
    }, onError: problem);
  }

  @override
  void dispose() {
    for (final sub in subscriptions) {
      sub.cancel();
    }
    input.dispose();
    search.dispose();
    focus.dispose();
    jump.dispose();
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
      resetSearch();
      unseen = 0;
      jump.value = false;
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
    } catch (_) {
      if (mounted) {
        failed[id] = body;
        if (game) toast(context, 'تعذر إرسال رسالة في الدردشة العامة');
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
    if (scroll.hasClients && scroll.positions.length == 1) scroll.jumpTo(0);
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
    final book = Pocket.of(widget.store);
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: panel,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (c) => SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  ListTile(
                    leading: Icon(
                      book.contains('saved', id)
                          ? Icons.bookmark_remove_outlined
                          : Icons.bookmark_add_outlined,
                    ),
                    title: Text(
                      book.contains('saved', id)
                          ? 'إزالة من المحفوظات'
                          : 'حفظ الرسالة',
                    ),
                    onTap: () => Navigator.pop(c, 'save'),
                  ),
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
          ),
    );
    if (!mounted || action == null) return;
    try {
      if (action == 'save') {
        final removing = book.contains('saved', id);
        await localSave(
          context,
          book.toggle('saved', id),
          removing ? 'أُزيلت من المحفوظات' : 'حُفظ رابط الرسالة على جهازك',
        );
      } else if (action == 'copy') {
        await Clipboard.setData(ClipboardData(text: str(m['text'], '')));
        if (mounted) toast(context, 'تم نسخ النص');
      } else if (action == 'reply') {
        setState(() {
          resetSearch();
          replyId = id;
          replyText = str(m['text']);
        });
        focus.requestFocus();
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

  @override
  Widget build(BuildContext c) {
    // The Firebase keys remain ordered incrementally. Only the small local
    // outbox (at most 12 entries) needs merging when an acknowledgement lags.
    final ids = messages.keys.toList();
    if (!game) {
      for (final id in [...sending.keys, ...failed.keys]) {
        if (messages.containsKey(id)) continue;
        final pos = ids.indexWhere((key) => key.compareTo(id) < 0);
        ids.insert(pos < 0 ? ids.length : pos, id);
      }
    }
    Fields row(String id) =>
        failed[id] ?? messages[id] ?? sending[id] ?? const {};
    if (term.isNotEmpty) {
      ids.removeWhere((id) {
        final m = row(id);
        return !normalize("${m['name']} ${m['text']}").contains(term);
      });
    }
    final writable = game ? widget.admin : widget.enabled;
    final canLoad = messages.length >= limit && limit < 600;
    final children = {for (int i = 0; i < ids.length; i++) ids[i]: i};
    Widget older() => TextButton.icon(
      onPressed:
          loading
              ? null
              : () => setState(() {
                limit += 60;
                listen(expanding: true);
              }),
      icon: const Icon(Icons.expand_less),
      label: Text(loading ? 'جارٍ التحميل…' : 'رسائل أقدم'),
    );
    Widget history() {
      if (error != null) {
        return Blank(
          icon: Icons.wifi_off,
          title: 'تعذّر تحميل المحادثة',
          detail: error!,
          action: TextButton(
            onPressed: () => setState(() => listen()),
            child: const Text('إعادة المحاولة'),
          ),
        );
      }
      if (ids.isEmpty) {
        if (loading) {
          return const Center(
            child: CircularProgressIndicator(strokeWidth: 2.5),
          );
        }
        if (term.isNotEmpty) {
          return Blank(
            icon: Icons.search_off_rounded,
            title: 'ماكو نتائج',
            detail: 'البحث يشمل الرسائل المحمّلة فقط.',
            action: canLoad ? older() : null,
          );
        }
        return Blank(
          icon: Icons.forum_outlined,
          title: 'بداية المحادثة',
          detail:
              game
                  ? 'هنا تظهر رسائل اللاعبين داخل السيرفر.'
                  : 'اكتب أول رسالة للمجتمع.',
        );
      }
      return Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: ListView.builder(
              key: PageStorageKey('thread/$game'),
              controller: scroll,
              reverse: true,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
              itemCount: ids.length + 1,
              findChildIndexCallback:
                  (key) => key is ValueKey<String> ? children[key.value] : null,
              itemBuilder: (c, i) {
                if (i == ids.length) {
                  return canLoad ? older() : const SizedBox.shrink();
                }
                final id = ids[i],
                    m = row(id),
                    uid = str(m['uid'], ''),
                    name = str(m['name']);
                final mine = !game && uid == widget.store.uid;
                final pending = !game && sending.containsKey(id),
                    retry = !game && failed.containsKey(id);
                final date = chatDay(m['at']);
                final divider =
                    date.isNotEmpty &&
                    (i == ids.length - 1 ||
                        date != chatDay(row(ids[i + 1])['at']));
                void profile() => showMember(context, widget.store, uid, name);
                return ChatBubble(
                  key: ValueKey(id),
                  name: name,
                  text: str(m['text']),
                  time: clock(m['at']),
                  date: divider ? date : null,
                  mine: mine,
                  waiting: pending,
                  avatar:
                      !game && !mine
                          ? MemberAvatar(
                            store: widget.store,
                            uid: uid,
                            name: name,
                            size: 33,
                          )
                          : null,
                  onProfile: !game && !mine ? profile : null,
                  onRally:
                      !game && callNumber(str(m['text'])) != null
                          ? () => openPage(
                            context,
                            'ساحة الفريق',
                            RallyPage(
                              widget.store,
                              config: widget.config,
                              fromRound: callNumber(str(m['text'])),
                            ),
                          )
                          : null,
                  onLongPress:
                      game || retry || pending ? null : () => menu(id, m),
                  reply:
                      m['replyId'] == null
                          ? null
                          : str(messages[m['replyId']]?['text'], 'رسالة سابقة'),
                  onRetry: retry && writable ? () => submit(id, m) : null,
                  onDiscard:
                      retry ? () => setState(() => failed.remove(id)) : null,
                );
              },
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: jump,
            builder:
                (c, away, _) =>
                    !away
                        ? const SizedBox.shrink()
                        : PositionedDirectional(
                          bottom: 10,
                          end: 16,
                          child: FloatingActionButton.small(
                            heroTag: null,
                            backgroundColor: raised,
                            foregroundColor: white,
                            onPressed: latest,
                            tooltip: 'آخر رسالة',
                            child: Badge(
                              isLabelVisible: unseen > 0,
                              backgroundColor: crimson,
                              textColor: ink,
                              label: Text('$unseen'),
                              child: const Icon(Icons.arrow_downward_rounded),
                            ),
                          ),
                        ),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (c, box) {
        final compact = box.maxHeight < 250;
        final tiny = box.maxHeight < 156;
        return Column(
          children: [
            if (searching)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 7),
                child: TextField(
                  controller: search,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: 'بحث بالرسائل المحمّلة أو الاسم',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      tooltip: 'إغلاق البحث',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(resetSearch),
                    ),
                  ),
                  onChanged: (v) => setState(() => term = normalize(v)),
                ),
              )
            else if (!compact)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 3, 14, 8),
                child: ChatSwitcher(
                  game: game,
                  onChange: toggle,
                  onSearch: () => setState(() => searching = true),
                  onSaved:
                      () => openPage(
                        context,
                        'الرسائل المحفوظة',
                        SavedMessages(widget.store),
                      ),
                ),
              ),
            Expanded(child: history()),
            if (!searching && !writable)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      color: muted,
                      size: 16,
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        game
                            ? 'دردشة اللعبة للقراءة فقط'
                            : 'المراسلة متوقفة حالياً',
                        style: soft,
                      ),
                    ),
                  ],
                ),
              )
            else if (!searching)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (replyId != null && !tiny)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          const Icon(Icons.reply_rounded, color: crimson),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              replyText ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: soft,
                            ),
                          ),
                          IconButton(
                            tooltip: 'إلغاء الرد',
                            onPressed:
                                () => setState(() {
                                  replyId = null;
                                  replyText = null;
                                }),
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                        ],
                      ),
                    ),
                  Composer(
                    input: input,
                    focus: focus,
                    send: send,
                    game: game,
                    maxLines:
                        compact
                            ? 1
                            : box.maxHeight < 350
                            ? 2
                            : 4,
                  ),
                ],
              ),
          ],
        );
      },
    );
  }
}

String chatDay(Object? x) {
  if (x is! num || !x.isFinite || x <= 0 || x > 8640000000000000) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(x.toInt()),
      now = DateTime.now();
  if (DateUtils.isSameDay(d, now)) return 'اليوم';
  if (DateUtils.isSameDay(d, DateTime(now.year, now.month, now.day - 1))) {
    return 'أمس';
  }
  return '${d.day} / ${d.month} / ${d.year}';
}

class ChatSwitcher extends StatelessWidget {
  final bool game;
  final ValueChanged<bool> onChange;
  final VoidCallback onSearch, onSaved;
  const ChatSwitcher({
    super.key,
    required this.game,
    required this.onChange,
    required this.onSearch,
    required this.onSaved,
  });
  @override
  Widget build(BuildContext c) => Row(
    children: [
      Expanded(
        child: Tile(
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              for (final flag in [false, true])
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: game == flag,
                    child: Material(
                      color:
                          game == flag
                              ? const Color(0xff38232b)
                              : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => onChange(flag),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                flag
                                    ? Icons.sports_esports_outlined
                                    : Icons.forum_outlined,
                                color: game == flag ? accent(c) : muted,
                                size: 18,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  flag ? 'اللعبة' : 'العامة',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: game == flag ? white : muted,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(width: 7),
      IconButton(
        tooltip: 'الرسائل المحفوظة',
        onPressed: onSaved,
        icon: const Icon(Icons.bookmarks_outlined, size: 21),
      ),
      IconButton.filledTonal(
        onPressed: onSearch,
        tooltip: 'بحث في المحادثة',
        style: IconButton.styleFrom(
          backgroundColor: panel,
          foregroundColor: white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        icon: const Icon(Icons.manage_search_rounded),
      ),
    ],
  );
}

class Composer extends StatelessWidget {
  final TextEditingController input;
  final FocusNode focus;
  final VoidCallback send;
  final bool game;
  final int maxLines;
  const Composer({
    super.key,
    required this.input,
    required this.focus,
    required this.send,
    this.game = false,
    this.maxLines = 4,
  });
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.fromLTRB(13, 5, 13, 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TextField(
            controller: input,
            focusNode: focus,
            minLines: 1,
            maxLines: maxLines,
            maxLength: 500,
            textInputAction: TextInputAction.newline,
            keyboardType: TextInputType.multiline,
            decoration: InputDecoration(
              counterText: '',
              hintText: game ? 'رسالة إلى السيرفر…' : 'اكتب رسالة…',
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              suffixIcon: ValueListenableBuilder<TextEditingValue>(
                valueListenable: input,
                builder: (c, value, _) {
                  final left = 500 - value.text.length;
                  return left > 50
                      ? const SizedBox.shrink()
                      : Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Text(
                          '$left',
                          style: TextStyle(
                            fontSize: 12,
                            color: left < 0 ? crimson : muted,
                          ),
                        ),
                      );
                },
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: input,
          builder:
              (c, v, _) => IconButton.filled(
                tooltip: 'إرسال',
                onPressed:
                    v.text.trim().isEmpty || v.text.trim().length > 500
                        ? null
                        : send,
                style: IconButton.styleFrom(
                  fixedSize: const Size.square(49),
                  disabledBackgroundColor: raised,
                  disabledForegroundColor: muted,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.send_rounded, size: 21),
              ),
        ),
      ],
    ),
  );
}

class ChatBubble extends StatelessWidget {
  final String name, text, time;
  final String? date, reply;
  final bool mine, waiting;
  final Widget? avatar;
  final VoidCallback? onProfile, onLongPress, onRetry, onDiscard, onRally;
  const ChatBubble({
    super.key,
    required this.name,
    required this.text,
    required this.time,
    required this.mine,
    this.date,
    this.reply,
    this.avatar,
    this.onProfile,
    this.onLongPress,
    this.onRetry,
    this.onDiscard,
    this.onRally,
    this.waiting = false,
  });
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      children: [
        if (date != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  child: Text(date!, style: soft),
                ),
                const Expanded(child: Divider()),
              ],
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          textDirection: mine ? TextDirection.ltr : TextDirection.rtl,
          children: [
            if (avatar != null) ...[
              InkWell(
                onTap: onProfile,
                customBorder: const CircleBorder(),
                child: avatar,
              ),
              const SizedBox(width: 7),
            ],
            Flexible(
              child: GestureDetector(
                onLongPress: onLongPress,
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(c).width * .77,
                  ),
                  decoration: BoxDecoration(
                    color: mine ? const Color(0xff44242e) : panel,
                    borderRadius: BorderRadius.only(
                      topRight: const Radius.circular(18),
                      topLeft: const Radius.circular(18),
                      bottomRight: Radius.circular(mine ? 18 : 5),
                      bottomLeft: Radius.circular(mine ? 5 : 18),
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(13, 8, 13, 7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!mine)
                        InkWell(
                          onTap: onProfile,
                          child: Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: accent(c),
                              fontSize: 13,
                            ),
                          ),
                        ),
                      if (reply != null)
                        Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 6,
                          ),
                          decoration: const BoxDecoration(
                            color: Colors.black26,
                            border: Border(
                              right: BorderSide(color: crimson, width: 2),
                            ),
                          ),
                          child: Text(
                            reply!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: soft,
                          ),
                        ),
                      Text(
                        text,
                        style: const TextStyle(fontSize: 15, height: 1.6),
                      ),
                      if (onRally != null)
                        TextButton.icon(
                          onPressed: onRally,
                          icon: const Icon(Icons.flag_outlined, size: 18),
                          label: const Text('افتح ساحة الفريق'),
                        ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            time,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              color: muted,
                              fontSize: 10.5,
                              height: 1.5,
                            ),
                          ),
                          if (mine) ...[
                            const SizedBox(width: 5),
                            Icon(
                              onDiscard != null
                                  ? Icons.error_outline
                                  : waiting
                                  ? Icons.schedule
                                  : Icons.done_rounded,
                              semanticLabel:
                                  onDiscard != null
                                      ? 'تعذّر الإرسال'
                                      : waiting
                                      ? 'جارٍ الإرسال'
                                      : 'أُرسلت',
                              size: 15,
                              color: onDiscard != null ? crimson : muted,
                            ),
                          ],
                        ],
                      ),
                      if (onDiscard != null)
                        const Text(
                          'تعذّر إرسال الرسالة',
                          style: TextStyle(color: crimson, fontSize: 12),
                        ),
                      if (onDiscard != null)
                        Wrap(
                          children: [
                            if (onRetry != null)
                              TextButton(
                                onPressed: onRetry,
                                child: const Text('إعادة الإرسال'),
                              ),
                            TextButton(
                              onPressed: onDiscard,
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
      ],
    ),
  );
}
