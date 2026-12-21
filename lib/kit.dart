import 'package:flutter/material.dart';
import 'data.dart';
import 'design.dart';

const soft = TextStyle(color: muted, fontSize: 12.5, height: 1.55);
const strong = TextStyle(fontSize: 16, fontWeight: FontWeight.w800);
const gap = SizedBox(height: 12);
const inset = EdgeInsets.fromLTRB(16, 10, 16, 28);
typedef Fields = Map<String, dynamic>;

List<MapEntry<String, dynamic>> newest(Object? data) {
  final rows = obj(data).entries.toList();
  rows.sort((a, b) => b.key.compareTo(a.key));
  return rows;
}

Future<void> openPage(BuildContext c, String title, Widget child) async {
  await Navigator.of(c).push<void>(
    MaterialPageRoute(
      builder:
          (d) => Scaffold(
            appBar: AppBar(title: Text(title)),
            body: SafeArea(child: child),
          ),
    ),
  );
}

Future<void> saveAction(
  BuildContext c,
  Future<void> Function() run, [
  String done = 'تم الحفظ',
]) async {
  try {
    await run();
    if (c.mounted && done.isNotEmpty) toast(c, done);
  } catch (e) {
    if (c.mounted) toast(c, explain(e));
  }
}

Future<bool> confirmAction(BuildContext c, String title, String detail) async =>
    await showDialog<bool>(
      context: c,
      builder:
          (d) => AlertDialog(
            title: Text(title),
            content: Text(detail),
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
    ) ??
    false;

Future<List<String>?> ask(
  BuildContext c,
  String title,
  List<String> labels, {
  List<String>? initial,
  List<int>? lengths,
  Set<int> numeric = const {},
  String? note,
  bool allowEmpty = false,
  String submit = 'متابعة',
}) async {
  return showModalBottomSheet<List<String>>(
    context: c,
    isScrollControlled: true,
    showDragHandle: true,
    builder:
        (d) => _Inputs(
          title,
          labels,
          initial,
          lengths,
          numeric,
          note,
          allowEmpty,
          submit,
        ),
  );
}

class _Inputs extends StatefulWidget {
  final String title, submit;
  final List<String> labels;
  final List<String>? initial;
  final List<int>? lengths;
  final Set<int> numeric;
  final String? note;
  final bool empty;
  const _Inputs(
    this.title,
    this.labels,
    this.initial,
    this.lengths,
    this.numeric,
    this.note,
    this.empty,
    this.submit,
  );
  @override
  State<_Inputs> createState() => _InputsState();
}

class _InputsState extends State<_Inputs> {
  late final fields = List.generate(
    widget.labels.length,
    (i) => TextEditingController(text: widget.initial?[i]),
  );
  final form = GlobalKey<FormState>();
  @override
  void dispose() {
    for (final f in fields) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(c).bottom,
      ),
      child: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.title, style: Theme.of(c).textTheme.titleLarge),
            if (widget.note != null) ...[gap, Text(widget.note!, style: soft)],
            for (final pair in widget.labels.asMap().entries) ...[
              gap,
              TextFormField(
                controller: fields[pair.key],
                textInputAction:
                    pair.key == fields.length - 1
                        ? TextInputAction.done
                        : TextInputAction.next,
                maxLength: widget.lengths?[pair.key] ?? 80,
                autofocus: pair.key == 0,
                keyboardType:
                    widget.numeric.contains(pair.key)
                        ? const TextInputType.numberWithOptions(decimal: true)
                        : TextInputType.text,
                decoration: InputDecoration(labelText: pair.value),
                validator:
                    (v) =>
                        !widget.empty && (v ?? '').trim().isEmpty
                            ? 'هذا الحقل مطلوب'
                            : null,
              ),
            ],
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(c, fields.map((e) => e.text.trim()).toList());
                }
              },
              child: Text(widget.submit),
            ),
          ],
        ),
      ),
    ),
  );
}

class Entry extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? detail;
  final VoidCallback? onTap;
  final Widget? trailing;
  const Entry(
    this.icon,
    this.title, {
    super.key,
    this.detail,
    this.onTap,
    this.trailing,
  });
  @override
  Widget build(BuildContext c) => ListTile(
    shape: const RoundedRectangleBorder(borderRadius: radius),
    contentPadding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    leading: Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: raised,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 21, color: white),
    ),
    title: Text(
      title,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
    ),
    subtitle: detail == null ? null : Text(detail!, style: soft),
    onTap: onTap,
    trailing:
        trailing ??
        (onTap == null
            ? null
            : const Icon(Icons.chevron_left_rounded, color: muted)),
  );
}

class Panel extends StatelessWidget {
  final List<Widget> children;
  const Panel(this.children, {super.key});
  @override
  Widget build(BuildContext c) => Tile(
    padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in children.asMap().entries) ...[
          if (e.key > 0 && e.value is Entry && children[e.key - 1] is Entry)
            const Divider(height: 1, indent: 12, endIndent: 12),
          e.value,
        ],
      ],
    ),
  );
}

class Watch extends StatefulWidget {
  final Store store;
  final String path;
  final int? limit;
  final bool sliver;
  final Widget Function(BuildContext, Fields) view;
  const Watch(
    this.store,
    this.path,
    this.view, {
    super.key,
    this.limit,
    this.sliver = false,
  });
  @override
  State<Watch> createState() => _WatchState();
}

class _WatchState extends State<Watch> {
  late Stream<Fields> stream;
  Widget? _visible;
  Widget wrap(Widget child) =>
      widget.sliver ? SliverToBoxAdapter(child: child) : child;
  void bind() {
    _visible = null;
    final q = widget.store.ref(widget.path);
    stream = (widget.limit == null
            ? q.onValue
            : q.orderByKey().limitToLast(widget.limit!).onValue)
        .map((event) => obj(event.snapshot.value));
  }

  @override
  void initState() {
    super.initState();
    bind();
  }

  @override
  void didUpdateWidget(covariant Watch old) {
    super.didUpdateWidget(old);
    if (widget.path != old.path ||
        widget.limit != old.limit ||
        widget.store != old.store) {
      bind();
    }
  }

  @override
  Widget build(BuildContext c) => StreamBuilder<Fields>(
    key: ValueKey((widget.path, widget.store)),
    stream: stream,
    builder: (c, s) {
      if (s.hasError) {
        _visible = null;
        return wrap(
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(explain(s.error!), style: soft),
                TextButton.icon(
                  onPressed: () => setState(bind),
                  icon: const Icon(Icons.refresh),
                  label: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          ),
        );
      }
      if (!s.hasData) {
        return wrap(
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        );
      }
      if (!TickerMode.of(c) && _visible != null) return _visible!;
      return _visible = widget.view(c, s.data!);
    },
  );
}
