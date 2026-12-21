import 'profile.dart';
import 'navigation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'data.dart';
import 'design.dart';
import 'events.dart';

class DataView extends StatefulWidget {
  final Query query;
  final Widget Function(BuildContext, Object?) render;
  final Object? filterKey;
  const DataView({
    super.key,
    required this.query,
    required this.render,
    this.filterKey,
  });
  // FlutterFire creates new reference objects on every ref() call.
  // A filtered query can only be reused when its modifiers match too.
  Object get source =>
      query is DatabaseReference && filterKey == null
          ? ('ref', query.path)
          : filterKey == null
          ? query
          : ('filtered', query.path, filterKey);
  @override
  State<DataView> createState() => _DataViewState();
}

class _DataViewState extends State<DataView> {
  late Stream<DatabaseEvent> stream;
  @override
  void initState() {
    super.initState();
    stream = widget.query.onValue;
  }

  @override
  void didUpdateWidget(covariant DataView old) {
    super.didUpdateWidget(old);
    if (old.source != widget.source) stream = widget.query.onValue;
  }

  @override
  Widget build(BuildContext c) => StreamBuilder<DatabaseEvent>(
    key: ValueKey(widget.source),
    stream: stream,
    builder: (c, s) {
      if (s.hasError) {
        return Blank(
          icon: Icons.lock_outline,
          title: 'تعذر قراءة البيانات',
          detail: explain(s.error!),
          action: TextButton(
            onPressed: () => setState(() => stream = widget.query.onValue),
            child: const Text('إعادة المحاولة'),
          ),
        );
      }
      if (!s.hasData) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: CircularProgressIndicator(),
          ),
        );
      }
      return widget.render(c, s.data!.snapshot.value);
    },
  );
}

class Reports extends StatelessWidget {
  final Store store;
  const Reports({super.key, required this.store});
  @override
  Widget build(BuildContext c) => Tile(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('بلاغات المجتمع', 'مراجعة الرسائل المبلّغ عنها'),
        DataView(
          query: store.ref('reports'),
          render: (c, v) {
            final entries = obj(v).entries.toList();
            return Column(
              children: [
                if (entries.isEmpty)
                  const Text(
                    'لا توجد بلاغات حالياً',
                    style: TextStyle(color: muted),
                  ),
                for (final e in entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: DataView(
                      query: store.ref('community/${e.key}'),
                      render: (c, message) {
                        final m = obj(message);
                        return Tile(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      str(m['name'], 'رسالة غير متاحة'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Tag(
                                    '${obj(e.value).length} بلاغ',
                                    emphasis: true,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                str(
                                  m['text'],
                                  'حُذفت الرسالة أو لم تعد متاحة.',
                                ),
                              ),
                              Text(
                                dateTimeLabel(m['at']),
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                children: [
                                  TextButton(
                                    onPressed: () => _resolve(c, e.key, false),
                                    child: const Text('تجاهل البلاغ'),
                                  ),
                                  if (message != null)
                                    TextButton(
                                      onPressed: () => _resolve(c, e.key, true),
                                      child: const Text('حذف الرسالة'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
  Future<void> _resolve(BuildContext c, String id, bool remove) async {
    final ok = await showDialog<bool>(
      context: c,
      builder:
          (d) => AlertDialog(
            title: Text(remove ? 'حذف الرسالة والبلاغ؟' : 'تجاهل البلاغ؟'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(d, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(d, true),
                child: const Text('تأكيد'),
              ),
            ],
          ),
    );
    if (ok != true || !c.mounted) return;
    try {
      if (remove) await store.ref('community/$id').remove();
      await store.ref('reports/$id').remove();
      if (c.mounted) toast(c, 'تمت المعالجة');
    } catch (e) {
      if (c.mounted) toast(c, explain(e));
    }
  }
}

class ControlPage extends StatefulWidget {
  final Store store;
  const ControlPage({super.key, required this.store});
  @override
  State<ControlPage> createState() => _ControlPageState();
}

class _ControlPageState extends State<ControlPage> {
  final input = TextEditingController();
  String kind = 'announce', filter = 'all';
  bool busy = false;
  static const labels = {
    'announce': 'إعلان داخل اللعبة',
    'command': 'أمر Minecraft',
    'pvpban': 'حظر PvP للاعب',
    'pvpunban': 'رفع حظر PvP',
    'limit': 'تحديد حد عنصر',
    'unlimit': 'إزالة حد عنصر',
    'chat': 'رسالة داخل اللعبة',
  };
  static const states = {
    'pending': 'بانتظار الجسر',
    'running': 'قيد التنفيذ',
    'done': 'تم التنفيذ',
    'failed': 'فشل التنفيذ',
  };
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final text = input.text.trim(), selected = kind;
    if (text.isEmpty || busy) return;
    if (selected == 'limit') {
      final parts = text.split(RegExp(r'\s+'));
      final count = parts.length == 2 ? int.tryParse(parts[1]) : null;
      if (parts.length != 2 ||
          !RegExp(r'^(minecraft:)?[a-z0-9_]+$').hasMatch(parts[0]) ||
          count == null ||
          count < 0 ||
          count > 100000) {
        toast(context, 'اكتب معرّف العنصر ثم العدد. مثال: stone 64');
        return;
      }
    }
    if (selected == 'unlimit' &&
        !RegExp(r'^(minecraft:)?[a-z0-9_]+$').hasMatch(text)) {
      toast(context, 'اكتب معرّف العنصر فقط.');
      return;
    }
    setState(() => busy = true);
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder:
            (c) => AlertDialog(
              title: Text(labels[selected]!),
              content: Text(text),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('إرسال'),
                ),
              ],
            ),
      );
      if (ok != true || !mounted) return;
      await widget.store.job(selected, text);
      if (mounted) {
        input.clear();
        toast(context, 'تم تسجيل الطلب. راقب نتيجة التنفيذ في السجل.');
      }
    } catch (e) {
      if (mounted) toast(context, explain(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => ListView(
    padding: const EdgeInsets.all(14),
    children: [
      const Heading('مركز التحكم', 'إرسال الطلبات الإدارية إلى الجسر'),
      Tile(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              key: ValueKey(kind),
              initialValue: kind,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'نوع الإجراء'),
              items:
                  labels.entries
                      .where((e) => e.key != 'chat')
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value),
                        ),
                      )
                      .toList(),
              onChanged:
                  busy
                      ? null
                      : (v) {
                        if (v != null) setState(() => kind = v);
                      },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: input,
              enabled: !busy,
              maxLength: 500,
              minLines: 1,
              maxLines: 4,
              textDirection:
                  kind == 'command' || kind == 'limit' || kind == 'unlimit'
                      ? TextDirection.ltr
                      : null,
              decoration: InputDecoration(
                hintText:
                    kind == 'limit'
                        ? 'stone 64'
                        : kind == 'unlimit'
                        ? 'stone'
                        : kind == 'command'
                        ? 'list'
                        : kind.startsWith('pvp')
                        ? 'اسم اللاعب'
                        : 'نص الإعلان',
              ),
            ),
            if (kind == 'command')
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: busy ? null : () => input.text = 'list',
                  icon: const Icon(Icons.terminal, size: 18),
                  label: const Text('تجهيز أمر list للاختبار'),
                ),
              ),
            FilledButton.icon(
              onPressed: busy ? null : submit,
              icon:
                  busy
                      ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : const Icon(Icons.send_outlined),
              label: Text(busy ? 'جاري تجهيز الطلب…' : 'إرسال إلى السيرفر'),
            ),
            const SizedBox(height: 10),
            const Text(
              'تظهر نتيجة التنفيذ في السجل بعد وصول رد السيرفر.',
              style: TextStyle(color: muted, fontSize: 12),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      const Heading('سجل الأوامر', 'تابع حالة آخر 30 طلب من الجسر'),
      Wrap(
        spacing: 6,
        runSpacing: 5,
        children: [
          for (final f in {'all': 'الكل', ...states}.entries)
            ChoiceChip(
              label: Text(f.value),
              selected: filter == f.key,
              onSelected: (_) => setState(() => filter = f.key),
            ),
        ],
      ),
      const SizedBox(height: 10),
      DataView(
        filterKey: 'last30',
        query: widget.store.ref('jobs').orderByKey().limitToLast(30),
        render: (c, v) {
          final entries =
              obj(v).entries
                  .where(
                    (e) => filter == 'all' || obj(e.value)['state'] == filter,
                  )
                  .toList()
                ..sort((a, b) => b.key.compareTo(a.key));
          return Column(
            children: [
              if (entries.isEmpty)
                const Blank(
                  icon: Icons.receipt_long_outlined,
                  title: 'لا توجد طلبات',
                  detail: 'ستظهر نتائج الطلبات هنا.',
                ),
              for (final e in entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _JobCard(
                    data: obj(e.value),
                    label:
                        obj(e.value)['kind'] == 'observerAction'
                            ? (str(obj(e.value)['text']).startsWith('worlds/1 ')
                                ? 'العوالم والتأثيرات'
                                : 'إدارة لاعب')
                            : (labels[obj(e.value)['kind']] ?? 'طلب إداري'),
                    stateLabel:
                        states[obj(e.value)['state']] ?? 'حالة غير معروفة',
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
}

class _JobCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final String label, stateLabel;
  const _JobCard({
    required this.data,
    required this.label,
    required this.stateLabel,
  });
  @override
  Widget build(BuildContext c) => Tile(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            Tag(stateLabel, emphasis: data['state'] == 'failed'),
          ],
        ),
        const SizedBox(height: 8),
        SelectableText(str(data['text'])),
        if (data['result'] != null) ...[
          const Divider(),
          Text(str(data['result']), style: const TextStyle(color: muted)),
        ],
        const SizedBox(height: 5),
        Text(
          'أُرسل: ${dateTimeLabel(data['at'])}',
          style: const TextStyle(color: muted, fontSize: 11),
        ),
        if (data['finished'] != null)
          Text(
            'انتهى: ${dateTimeLabel(data['finished'])}',
            style: const TextStyle(color: muted, fontSize: 11),
          ),
      ],
    ),
  );
}

class MembersPage extends StatefulWidget {
  final Store store;
  const MembersPage({super.key, required this.store});
  @override
  State<MembersPage> createState() => _MembersPageState();
}

class _MembersPageState extends State<MembersPage> {
  String query = '', filter = 'all';
  @override
  Widget build(BuildContext c) => DataView(
    query: widget.store.ref('profiles'),
    render:
        (c, v) => DataView(
          query: widget.store.ref('roles'),
          render: (c, r) {
            final roles = obj(r);
            final members =
                obj(v).entries
                    .where(
                      (e) =>
                          e.key != widget.store.uid
                              ? roles[e.key] != 'bridge'
                              : true,
                    )
                    .toList();
            final shown =
                members
                    .where(
                      (e) =>
                          (filter == 'all' ||
                              (roles[e.key] == 'admin' ? 'admin' : 'member') ==
                                  filter) &&
                          normalize(
                            str(obj(e.value)['name']),
                          ).contains(normalize(query)),
                    )
                    .toList()
                  ..sort(
                    (a, b) => str(
                      obj(a.value)['name'],
                    ).compareTo(str(obj(b.value)['name'])),
                  );
            return ListView.builder(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(14),
              itemCount: shown.length + 1,
              itemBuilder: (c, i) {
                if (i == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Heading('إدارة الأعضاء', '${members.length} حساب مسجل'),
                      TextField(
                        onChanged: (v) => setState(() => query = v),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'البحث عن عضو',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final e
                              in {
                                'all': 'الكل',
                                'admin': 'الإدارة',
                                'member': 'الأعضاء',
                              }.entries)
                            ChoiceChip(
                              label: Text(e.value),
                              selected: filter == e.key,
                              onSelected: (_) => setState(() => filter = e.key),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (shown.isEmpty)
                        const Blank(
                          icon: Icons.group_outlined,
                          title: 'لا توجد نتائج',
                          detail: 'غيّر البحث أو التصفية.',
                        ),
                    ],
                  );
                }
                final e = shown[i - 1];
                return Padding(
                  key: ValueKey(e.key),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Tile(
                    child: Row(
                      children: [
                        MemberAvatar(
                          store: widget.store,
                          uid: e.key,
                          name: str(obj(e.value)['name']),
                          size: 40,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                str(obj(e.value)['name']),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Tag(
                                roles[e.key] == 'admin' ? 'ADMIN' : 'MEMBER',
                                emphasis: roles[e.key] == 'admin',
                              ),
                            ],
                          ),
                        ),
                        if (e.key == widget.store.uid)
                          const Text('أنت', style: TextStyle(color: muted))
                        else
                          PopupMenuButton<String>(
                            onSelected:
                                (role) => _setRole(
                                  c,
                                  e.key,
                                  str(obj(e.value)['name']),
                                  role,
                                ),
                            itemBuilder:
                                (_) => const [
                                  PopupMenuItem(
                                    value: 'admin',
                                    child: Text('تعيين Admin'),
                                  ),
                                  PopupMenuItem(
                                    value: 'member',
                                    child: Text('تعيين Member'),
                                  ),
                                ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
  );
  Future<void> _setRole(
    BuildContext c,
    String uid,
    String name,
    String role,
  ) async {
    final ok = await showDialog<bool>(
      context: c,
      builder:
          (d) => AlertDialog(
            title: const Text('تغيير الصلاحيات'),
            content: Text('تعيين $name إلى $role؟'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(d, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(d, true),
                child: const Text('تأكيد'),
              ),
            ],
          ),
    );
    if (ok != true || !c.mounted) return;
    try {
      await widget.store.ref('roles/$uid').set(role);
      if (c.mounted) toast(c, 'تم تحديث الرتبة');
    } catch (e) {
      if (c.mounted) toast(c, explain(e));
    }
  }
}
