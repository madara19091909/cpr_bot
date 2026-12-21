import 'package:flutter/material.dart';
import 'design.dart';

const sections = ['الدردشة', 'النادي', 'السوق', 'حسابي'];
const _normal = [
  Icons.chat_bubble_outline_rounded,
  Icons.groups_2_outlined,
  Icons.storefront_outlined,
  Icons.person_outline_rounded,
];
const _active = [
  Icons.chat_bubble_rounded,
  Icons.groups_2_rounded,
  Icons.storefront_rounded,
  Icons.person_rounded,
];

class MainHeader extends StatelessWidget {
  final int index;
  final VoidCallback? onAdmin;
  final VoidCallback onProfile, onSearch;
  final Widget avatar, connection;
  const MainHeader({
    super.key,
    required this.index,
    this.onAdmin,
    required this.onProfile,
    required this.onSearch,
    required this.avatar,
    required this.connection,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(14, 7, 16, 9),
    child: Row(
      children: [
        if (onAdmin != null)
          IconButton.filledTonal(
            tooltip: 'لوحة الإدارة',
            onPressed: onAdmin,
            style: IconButton.styleFrom(
              backgroundColor: panel,
              foregroundColor: white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.menu_rounded),
          )
        else
          const Mark(size: 39),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'DAMAR',
                style: eyebrow.copyWith(color: accent(context)),
                textDirection: TextDirection.ltr,
              ),
              Text(
                sections[index],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  height: 1.4,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'اختصارات وبحث',
          onPressed: onSearch,
          icon: const Icon(Icons.search_rounded, size: 25),
        ),
        const SizedBox(width: 4),
        Semantics(
          button: true,
          label: 'حسابي',
          child: InkWell(
            onTap: onProfile,
            customBorder: const CircleBorder(),
            child: SizedBox.square(
              dimension: 46,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  avatar,
                  Positioned(bottom: 1, right: 1, child: connection),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class DamarBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> select;
  const DamarBar({super.key, required this.index, required this.select});
  @override
  Widget build(BuildContext c) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Color(0xff131419),
      border: Border(top: BorderSide(color: line, width: .7)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            for (int i = 0; i < sections.length; i++)
              Expanded(
                child: Semantics(
                  selected: i == index,
                  button: true,
                  child: InkWell(
                    onTap: () => select(i),
                    borderRadius: radius,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration:
                              MediaQuery.disableAnimationsOf(c)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 155),
                          height: 3,
                          width: index == i ? 30 : 0,
                          decoration: BoxDecoration(
                            color: accent(c),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 9),
                        Icon(
                          i == index ? _active[i] : _normal[i],
                          size: 23,
                          color: i == index ? accent(c) : muted,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          sections[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: i == index ? white : muted,
                          ),
                        ),
                        const SizedBox(height: 7),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class SectionStrip extends StatefulWidget {
  final int index;
  final ValueChanged<int> select;
  final List<String> labels;
  final List<IconData>? icons;
  const SectionStrip({
    super.key,
    required this.index,
    required this.select,
    required this.labels,
    this.icons,
  });
  @override
  State<SectionStrip> createState() => _StripState();
}

class _StripState extends State<SectionStrip> {
  final controller = ScrollController();
  final keys = <int, GlobalKey>{};
  @override
  void initState() {
    super.initState();
    reveal();
  }

  @override
  void didUpdateWidget(SectionStrip old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) reveal();
  }

  void reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !controller.hasClients) return;
    final target = keys[widget.index]?.currentContext?.findRenderObject();
    if (target != null) {
      controller.position.ensureVisible(
        target,
        alignment: .5,
        duration:
            MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 160),
        curve: Curves.easeOut,
      );
    }
  });
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: controller,
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final e in widget.labels.asMap().entries)
          Padding(
            key: keys.putIfAbsent(e.key, () => GlobalKey()),
            padding: const EdgeInsetsDirectional.only(end: 7),
            child: Semantics(
              selected: widget.index == e.key,
              button: true,
              child: Material(
                color: widget.index == e.key ? white : panel,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => widget.select(e.key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.icons != null) ...[
                          Icon(
                            widget.icons![e.key],
                            size: 17,
                            color: widget.index == e.key ? ink : muted,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          e.value,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: widget.index == e.key ? ink : muted,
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
  );
}

typedef ShortcutItem = ({String title, IconData icon, VoidCallback action});

class Launcher extends StatefulWidget {
  final List<ShortcutItem> items;
  const Launcher(this.items, {super.key});
  @override
  State<Launcher> createState() => _LauncherState();
}

class _LauncherState extends State<Launcher> {
  String term = '';
  @override
  Widget build(BuildContext c) {
    final items =
        widget.items.where((v) => normalize(v.title).contains(term)).toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          12 + MediaQuery.viewInsetsOf(c).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              autofocus: true,
              onChanged: (v) => setState(() => term = normalize(v)),
              decoration: const InputDecoration(
                hintText: 'وين تريد تروح؟',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: items.isEmpty ? 1 : items.length,
                itemBuilder: (c, i) {
                  if (items.isEmpty) {
                    return const ListTile(title: Text('ماكو قسم بهذا الاسم'));
                  }
                  final item = items[i];
                  return ListTile(
                    leading: Icon(item.icon, color: muted),
                    title: Text(item.title),
                    trailing: const Icon(Icons.arrow_back_rounded, size: 18),
                    onTap: () => Navigator.pop(c, item),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final _alef = RegExp('[إآأ]'), _diacritics = RegExp('[ً-ْـ]');
String normalize(String s) => s
    .toLowerCase()
    .trim()
    .replaceAll(_alef, 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('_', ' ')
    .replaceAll(_diacritics, '');
