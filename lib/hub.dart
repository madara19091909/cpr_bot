part of 'community.dart';

// Keep these reads on the opened route. No fan-out to other players' records.
typedef ActivityLink = ({String id, String kind, String title, int until});
List<ActivityLink> nextActivities(Fields events, Fields polls, int now) {
  final list = <ActivityLink>[];
  for (final pair in [('events', events), ('polls', polls)]) {
    for (final entry in pair.$2.entries) {
      final record = obj(entry.value),
          ends = units(record['until']),
          title = str(record['title'], '').trim();
      if (ends > now && title.isNotEmpty) {
        list.add((id: entry.key, kind: pair.$1, title: title, until: ends));
      }
    }
  }
  list.sort((a, b) {
    final byTime = a.until.compareTo(b.until);
    return byTime == 0 ? a.id.compareTo(b.id) : byTime;
  });
  return list;
}

String memberCountdown(int millis) {
  final minutes = (millis / 60000).ceil();
  if (minutes <= 0) return 'انتهى';
  if (minutes < 60) return 'باقي $minutes د';
  if (minutes < 1440) return 'باقي ${minutes ~/ 60} س ${minutes % 60} د';
  return 'باقي ${minutes ~/ 1440} يوم و ${(minutes ~/ 60) % 24} س';
}

class PersonalHub extends StatelessWidget {
  final Store store;
  const PersonalHub(this.store, {super.key});

  @override
  Widget build(BuildContext c) {
    final uid = store.uid;
    return ListView(
      key: PageStorageKey('hub/$uid'),
      padding: inset,
      children: [
        _Departure(store),
        gap,
        Watch(
          store,
          'playerStats/$uid',
          (c, stats) =>
              stats.isNotEmpty
                  ? PersonalGoal(store, stats)
                  : Entry(
                    Icons.link_rounded,
                    'تحدّيات اللعب',
                    detail: 'اربط حسابك وادخل السيرفر لتظهر إحصائياتك.',
                  ),
        ),
        const SizedBox(height: 18),
        const Text('قبل ما ينتهي الوقت', style: strong),
        gap,
        _Schedule(store),
        const SizedBox(height: 18),
        const Text('اختصاراتي', style: strong),
        gap,
        Panel([
          Entry(
            Icons.markunread_mailbox_outlined,
            'بريدي',
            detail: 'راجع أغراضك وحالة صندوقك',
            onTap: () => openPage(c, 'السوق', MarketPage(store, start: 2)),
          ),
          Entry(
            Icons.place_outlined,
            'مواقعي الخاصة',
            detail: 'تعديل ونسخ إحداثياتك',
            onTap:
                () => openPage(
                  c,
                  'دفتر الرحلات',
                  Journeys(store, start: 1, initial: homeDim(Pocket.of(store))),
                ),
          ),
        ]),
      ],
    );
  }
}

String homeDim(Pocket book) {
  final id = book.list('homeDim').firstOrNull;
  return worldIds.contains(id) ? id! : 'overworld';
}

class _Departure extends StatelessWidget {
  final Store store;
  const _Departure(this.store);
  @override
  Widget build(BuildContext c) {
    final book = Pocket.of(store);
    return ListenableBuilder(
      listenable: book,
      builder: (c, _) {
        if (!book.loaded) return const LinearProgressIndicator();
        if (!book.available) {
          return const Tile(
            child: Text('تعذّر فتح الحفظ المحلي. تأكد من تحديث تطبيق أندرويد.'),
          );
        }
        final d = homeDim(book);
        final checklist = [
          for (final v in supplies[d]!) v.$2,
          ...book.list('pack/$d'),
        ];
        final checked = book.list('tick/$d').toSet();
        final total = checklist.length,
            ready = checklist.where(checked.contains).length;
        final pins = book.entries('pins').where((p) => p['dim'] == d).length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Panorama(
              d,
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'وجهتي المفضلة',
                            style: TextStyle(color: white, fontSize: 13),
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'تغيير الوجهة',
                          icon: const Icon(Icons.tune_rounded, color: white),
                          initialValue: d,
                          onSelected:
                              (v) => localSave(
                                c,
                                book.edit((next) => next['homeDim'] = [v]),
                              ),
                          itemBuilder:
                              (c) => [
                                for (final dim in worldIds)
                                  PopupMenuItem(
                                    value: dim,
                                    child: Text(worldNames[dim]!),
                                  ),
                              ],
                        ),
                      ],
                    ),
                    Text(
                      worldNames[d]!,
                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'الحقيبة  $ready من $total',
                            style: const TextStyle(
                              color: white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xc4121318),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          child: Text(
                            'المواقع  $pins',
                            style: const TextStyle(fontSize: 12, color: white),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    LinearProgressIndicator(
                      value: ready / total,
                      minHeight: 6,
                      backgroundColor: const Color(0x66565660),
                      color: crimson,
                    ),
                    gap,
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: const Color(0xcc101115),
                        foregroundColor: white,
                      ),
                      onPressed:
                          () => openPage(
                            c,
                            'دفتر الرحلات',
                            Journeys(store, initial: d),
                          ),
                      icon: const Icon(Icons.backpack_outlined, size: 19),
                      label: Text(
                        ready == total ? 'مراجعة حقيبتي' : 'تجهيز الرحلة',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            gap,
            Row(
              children: [
                Expanded(
                  child: _small(
                    c,
                    Icons.bookmarks_outlined,
                    'المحفوظات',
                    book.list('saved').length,
                    () => openPage(c, 'الرسائل المحفوظة', SavedMessages(store)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _small(
                    c,
                    Icons.star_rounded,
                    'عروضي المفضلة',
                    book.list('watch').length,
                    () => openPage(
                      c,
                      'مفضلة السوق',
                      MarketPage(store, favorites: true),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _small(
    BuildContext c,
    IconData icon,
    String label,
    int count,
    VoidCallback tap,
  ) => Material(
    color: panel,
    borderRadius: radius,
    child: InkWell(
      borderRadius: radius,
      onTap: tap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: accent(c), size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text('$count', style: strong)),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 13,
                  color: muted,
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(label, style: soft.copyWith(color: white)),
          ],
        ),
      ),
    ),
  );
}

class _Schedule extends StatefulWidget {
  final Store store;
  const _Schedule(this.store);
  @override
  State<_Schedule> createState() => _ScheduleState();
}

class _ScheduleState extends State<_Schedule> {
  late final Timer timer;
  bool all = false;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted && TickerMode.of(context)) setState(() {});
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final s = widget.store;
    return Watch(
      s,
      'events',
      (c, events) => Watch(s, 'polls', (c, polls) {
        final now = DateTime.now().millisecondsSinceEpoch;
        final active = nextActivities(events, polls, now);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (active.isEmpty)
              const Tile(
                child: Text(
                  'ماكو فعالية أو تصويت مفتوح بين آخر المشاركات.',
                  style: soft,
                ),
              )
            else
              Panel([
                for (final link in active.take(all ? active.length : 3))
                  Entry(
                    link.kind == 'events'
                        ? Icons.emoji_events_outlined
                        : Icons.how_to_vote_outlined,
                    link.title,
                    detail:
                        "${link.kind == 'events' ? 'فعالية' : 'تصويت'}  •  ${memberCountdown(link.until - now)}",
                    onTap:
                        () => openPage(
                          c,
                          labels[link.kind]!,
                          Feed(s, link.kind, focusId: link.id),
                        ),
                  ),
              ]),
            if (active.length > 3)
              TextButton(
                onPressed: () => setState(() => all = !all),
                child: Text(all ? 'طي القائمة' : 'عرض الكل (${active.length})'),
              ),
            const SizedBox(height: 6),
            const Text(
              'من آخر 20 فعالية و20 تصويت، الأقرب للانتهاء أولاً.',
              style: soft,
            ),
          ],
        );
      }, limit: 20),
      limit: 20,
    );
  }
}
