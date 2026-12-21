import 'pocket.dart';
import 'navigation.dart';
import 'dart:convert';
import 'dart:math';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data.dart';
import 'design.dart';
import 'events.dart';
import 'item_textures.dart';
import 'kit.dart';

String latin(String input) {
  const nums = '٠١٢٣٤٥٦٧٨٩';
  return input
      .split('')
      .map(
        (s) =>
            nums.contains(s)
                ? nums.indexOf(s).toString()
                : s == '٫'
                ? '.'
                : s,
      )
      .join();
}

int units(Object? v) => v is int ? v : 0;
int whole(String s) => int.tryParse(latin(s)) ?? 0;
int amount(String input) {
  final s = latin(input.trim());
  if (!RegExp(r'^\d{1,8}(?:\.\d{1,2})?$').hasMatch(s)) return 0;
  final parts = s.split('.');
  final result =
      int.parse(parts.first) * 100 +
      (parts.length > 1 ? int.parse(parts.last.padRight(2, '0')) : 0);
  return result <= 1000000000 ? result : 0;
}

String ork(int v) =>
    '${v < 0 ? '-' : ''}${v.abs() ~/ 100}.${(v.abs() % 100).toString().padLeft(2, '0')} ORK';
int holds(Fields a) =>
    obj(a['holds']).values.fold(0, (n, b) => n + units(obj(b)['price']));
int slots(Fields a) {
  final items = {...obj(a['mail'])};
  for (final h in obj(a['holds']).values) {
    final b = obj(h), id = str(b['item']);
    items[id] = units(items[id]) + units(b['count']);
  }
  return items.values.fold(0, (s, n) => s + ((units(n) + 63) ~/ 64));
}

bool originalLot(String id) => RegExp(r'^LR[0-9]{12,}$').hasMatch(id);
String assetId(String key, Fields asset) => str(asset['id'], key);
String assetLabel(String key, Fields asset) {
  final type = assetId(key, asset);
  return str(asset['name'], type).replaceAll('_', ' ');
}

String assetQuantity(String key, Fields asset, Object? count) =>
    originalLot(key) ? '× ${units(asset['amount'])}' : '× ${units(count)}';

class AssetDetails extends StatelessWidget {
  final Fields asset;
  const AssetDetails(this.asset, {super.key});
  @override
  Widget build(BuildContext c) {
    if (asset.isEmpty) return const SizedBox.shrink();
    return TextButton.icon(
      icon: const Icon(Icons.info_outline, size: 17),
      label: const Text('تفاصيل الرزمة الأصلية'),
      onPressed:
          () => showDialog<void>(
            context: c,
            builder:
                (d) => AlertDialog(
                  title: Text(assetLabel(str(asset['id']), asset)),
                  content: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText(
                          str(asset['id']),
                          textDirection: TextDirection.ltr,
                        ),
                        Text('الكمية الأصلية: ${units(asset['amount'])}'),
                        if (asset['maxDurability'] is int)
                          Text(
                            'المتانة: ${units(asset['maxDurability']) - units(asset['damage'])} / ${units(asset['maxDurability'])}',
                          ),
                        if (asset['enchantmentsAvailable'] != true)
                          const Text(
                            'بيانات التطويرات غير متاحة للعرض؛ الرزمة نفسها محفوظة.',
                          ),
                        for (final e in seq(asset['enchantments']))
                          Text('${obj(e)['id']} • ${obj(e)['level']}'),
                        for (final v in seq(asset['lore'])) Text(str(v)),
                        const SizedBox(height: 8),
                        const Text(
                          'البيانات الخاصة بالمود قد لا تظهر هنا، لكن يجري حفظ بيانات الرزمة الأصلية داخل اللعبة، ولا تُنشأ من معرّف العنصر فقط.',
                          style: soft,
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(d),
                      child: const Text('إغلاق'),
                    ),
                  ],
                ),
          ),
    );
  }
}

bool live(Fields pulse) {
  final age = DateTime.now().millisecondsSinceEpoch - units(pulse['at']);
  return const {3, 4}.contains(pulse['version']) &&
      age >= -15000 &&
      age < 30000;
}

Future<void> pairAccount(BuildContext c, Store s) async {
  try {
    final random = Random.secure(), uid = s.uid;
    final token =
        List.generate(
          16,
          (_) => random.nextInt(16).toRadixString(16),
        ).join().toUpperCase();
    await s.ref('pairing/$uid').set({
      'token': token,
      'at': ServerValue.timestamp,
    });
    if (!c.mounted) return;
    await showDialog<void>(
      context: c,
      builder:
          (d) => AlertDialog(
            title: const Text('رمز ربط اللاعب'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'افتح الصراف داخل العالم وأدخل الرمز خلال ٥ دقائق. تأكّد من اسم الحساب قبل الموافقة. لا تشارك الرمز مع أي شخص.',
                ),
                gap,
                SelectableText(
                  token,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    letterSpacing: 1,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: accent(c),
                  ),
                ),
                TextButton.icon(
                  onPressed:
                      () => Clipboard.setData(ClipboardData(text: token)),
                  icon: const Icon(Icons.copy),
                  label: const Text('نسخ الرمز'),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(d),
                child: const Text('إغلاق'),
              ),
            ],
          ),
    );
  } catch (e) {
    if (c.mounted) toast(c, explain(e));
  }
}

final _submitting = <String>{};
Future<void> order(BuildContext c, Store s, Fields body, String detail) async {
  final uid = s.uid;
  if (!_submitting.add(uid)) return;
  try {
    if (!await confirmAction(c, 'مراجعة الطلب', detail)) return;
    final connected =
        (await FirebaseDatabase.instance.ref('.info/connected').onValue.first)
            .snapshot
            .value ==
        true;
    final pulse = obj((await s.ref('bankPulse').get()).value);
    if (!connected || !live(pulse)) throw Exception('الجسر غير متصل حالياً');
    final result = obj((await s.ref('ork/results/$uid').get()).value);
    final queue = s.ref('orkQueue/$uid');
    if ((await queue.get()).exists) {
      throw Exception('عندك طلب قيد المعالجة، انتظر النتيجة');
    }
    final n = units(result['n']) + 1;
    if (uid != s.uid) return;
    await queue.set({
      'n': n,
      'payload': jsonEncode(body),
      'at': ServerValue.timestamp,
    });
    if (c.mounted) toast(c, 'وصل الطلب للطابور، بانتظار تأكيد الجسر');
    final data = await s
        .ref('ork/results/$uid')
        .onValue
        .firstWhere((x) => units(obj(x.snapshot.value)['n']) >= n)
        .timeout(const Duration(seconds: 24));
    final last = obj(data.snapshot.value);
    if (c.mounted && last['n'] == n) toast(c, str(last['message']));
  } on FormatException {
    if (c.mounted) toast(c, 'راجع تفاصيل الطلب');
  } catch (e) {
    if (c.mounted) {
      toast(
        c,
        e.toString().contains('Timeout')
            ? 'لم تتأكد النتيجة، راجع آخر طلب قبل المحاولة مجدداً'
            : explain(e),
      );
    }
  } finally {
    _submitting.remove(uid);
  }
}

class WalletCard extends StatefulWidget {
  final Fields account;
  final VoidCallback? onSend, onMail;
  final Pocket? storage;
  const WalletCard(
    this.account, {
    super.key,
    this.onSend,
    this.onMail,
    this.storage,
  });
  @override
  State<WalletCard> createState() => _WalletCardState();
}

class _WalletCardState extends State<WalletCard> {
  bool? _hidden;
  bool get hidden =>
      _hidden ??
      (widget.storage != null &&
          (!widget.storage!.loaded ||
              widget.storage!.contains('settings', 'balanceHidden')));
  Future<void> flip() async {
    final next = !hidden;
    setState(() => _hidden = next);
    final book = widget.storage;
    if (book != null && book.available) {
      await localSave(
        context,
        book.edit((data) {
          final current = book.list('settings')..remove('balanceHidden');
          if (next) current.add('balanceHidden');
          data['settings'] = current;
        }),
      );
      if (mounted &&
          _hidden == next &&
          book.contains('settings', 'balanceHidden') == next) {
        setState(() => _hidden = null);
      }
    }
  }

  @override
  Widget build(BuildContext c) {
    final a = widget.account,
        held = holds(a),
        used = slots(a),
        frozen = a['frozen'] == true;
    final balance = ork(units(a['balance']) - held);
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xff55313c)),
        borderRadius: radius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff612737), Color(0xff2c1e29), Color(0xff1c1a22)],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 7, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: accent(c),
                size: 21,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  frozen ? 'المحفظة موقوفة' : 'الرصيد المتاح',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                tooltip: hidden ? 'إظهار الرصيد' : 'إخفاء الرصيد',
                onPressed: flip,
                icon: Icon(
                  hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                ),
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                hidden ? '••••• ORK' : balance,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontSize: 32,
                  height: 1.25,
                  fontFamily: 'DamarLatin',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            hidden
                ? 'الرصيد والمبالغ المحجوزة مخفية'
                : 'محجوز للمزادات  •  \u2066${ork(held)}\u2069',
            style: const TextStyle(fontSize: 12, color: Color(0xffdcc5cf)),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: widget.onMail,
                  borderRadius: BorderRadius.circular(9),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.markunread_mailbox_outlined,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'البريد  $used من 54',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        LinearProgressIndicator(
                          value: (used / 54).clamp(0.0, 1.0),
                          backgroundColor: Colors.white12,
                          minHeight: 4,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (widget.onSend != null) ...[
                const SizedBox(width: 17),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    backgroundColor: white,
                  ),
                  onPressed: frozen ? null : widget.onSend,
                  icon: const Icon(Icons.north_east_rounded, size: 17),
                  label: const Text('تحويل'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

enum ListingOrder { newest, cheapest, highest, perItem }

// Price applies to a whole lot at a table/auction, and one piece in a loose listing.
int perPurchase(Fields l) {
  final amount =
      l['table'] == true || originalLot(str(l['item']))
          ? units(obj(l['asset'])['amount'])
          : l['ends'] != null
          ? units(l['count'])
          : 1;
  return amount > 0 ? amount : 1;
}

String perItemLabel(Fields l) {
  final v = units(l['price']) / (100 * perPurchase(l));
  return v < 0.0001 && v > 0
      ? 'أقل من 0.0001 أورك للقطعة'
      : 'تقريباً ${v.toStringAsFixed(4).replaceFirst(RegExp(r"0{1,2}$"), "")} أورك للقطعة';
}

// One index per pair of Firebase snapshots. Subsequent keystrokes only
// filter ordered rows. Item labels are normalized lazily on the first search.
class ListingIndex {
  final Fields market, shops;
  ListingIndex(this.market, this.shops);
  late final List<MapEntry<String, Fields>> _base = [
    for (final entry in market.entries) MapEntry(entry.key, obj(entry.value)),
  ];
  final _terms = <String, String>{};
  final _orders = <ListingOrder, List<MapEntry<String, Fields>>>{};
  String _searchable(
    MapEntry<String, Fields> e,
  ) => _terms.putIfAbsent(e.key, () {
    final l = e.value, asset = obj(l['asset']), key = str(l['item']);
    return normalize(
      "${assetId(key, asset)} ${assetLabel(key, asset)} ${str(l['name'], '')} ${str(obj(shops[l['owner']])['name'], '')}",
    );
  });
  List<MapEntry<String, Fields>> select({
    required bool auction,
    String owner = '',
    String filter = '',
    ListingOrder sort = ListingOrder.newest,
  }) {
    final term = normalize(filter);
    final sorted = _orders.putIfAbsent(sort, () {
      final items = _base.toList();
      items.sort((a, b) {
        if (sort == ListingOrder.perItem) {
          final cost = (units(a.value['price']) * perPurchase(b.value))
              .compareTo(units(b.value['price']) * perPurchase(a.value));
          if (cost != 0) return cost;
        } else if (sort != ListingOrder.newest) {
          final price = units(
            a.value['price'],
          ).compareTo(units(b.value['price']));
          if (price != 0) return sort == ListingOrder.cheapest ? price : -price;
        }
        return b.key.compareTo(a.key);
      });
      return items;
    });
    return sorted
        .where(
          (e) =>
              (e.value['ends'] != null) == auction &&
              (owner.isEmpty || e.value['owner'] == owner) &&
              (term.isEmpty || _searchable(e).contains(term)),
        )
        .toList(growable: false);
  }
}

class MarketPage extends StatefulWidget {
  final Store store;
  final int start;
  final bool favorites;
  const MarketPage(
    this.store, {
    super.key,
    this.start = 0,
    this.favorites = false,
  });
  @override
  State<MarketPage> createState() => _MarketState();
}

class _MarketState extends State<MarketPage> {
  Store get s => widget.store;
  late final uid = s.uid;
  late int tab = widget.start;
  final search = TextEditingController();
  String owner = '';
  ListingOrder sort = ListingOrder.newest;
  ListingIndex? index;
  late final book = Pocket.of(s);
  late bool savedOnly = widget.favorites;
  void changed() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    book.addListener(changed);
  }

  @override
  void dispose() {
    book.removeListener(changed);
    search.dispose();
    super.dispose();
  }

  void choose(int next) {
    if (tab == next) return;
    index = null;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      tab = next;
      sort = ListingOrder.newest;
      search.clear();
      owner = '';
      savedOnly = widget.favorites && next < 2;
    });
  }

  Future<void> transfer() async {
    try {
      final names = obj((await s.ref('playerNames').get()).value)..remove(uid);
      if (!mounted) return;
      final to = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder:
            (c) => SafeArea(
              child: ListView(
                shrinkWrap: true,
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('اختر حساب اللعبة المستلم', style: strong),
                  ),
                  if (names.isEmpty)
                    const ListTile(title: Text('ماكو حسابات مرتبطة ثانية')),
                  for (final e in names.entries)
                    ListTile(
                      title: Text(str(e.value)),
                      subtitle: Text(e.key, style: soft),
                      onTap: () => Navigator.pop(c, e.key),
                    ),
                ],
              ),
            ),
      );
      if (to == null || !mounted) return;
      final fields = await ask(
        context,
        'تحويل إلى ${names[to]}',
        ['المبلغ بالأورك'],
        numeric: {0},
        lengths: [11],
      );
      if (fields == null || !mounted) return;
      final v = amount(fields.first);
      if (v <= 0) {
        toast(context, 'أدخل مبلغاً صحيحاً بمنزلتين كحد أقصى');
        return;
      }
      await order(context, s, {
        'op': 'send',
        'to': to,
        'price': v,
        'name': names[to],
      }, 'تحويل ${ork(v)} إلى ${names[to]}؟ التحويل نهائي.');
    } catch (e) {
      if (mounted) toast(context, explain(e));
    }
  }

  Future<void> offer(String item, int max, bool auction, Fields asset) async {
    final original = originalLot(item);
    if (original && asset.isEmpty) {
      toast(context, 'تعذر قراءة بيانات الرزمة');
      return;
    }
    final fields = await ask(
      context,
      auction ? 'مزاد جديد' : 'عرض في متجري',
      [
        if (!original) 'الكمية • المتاح $max',
        original
            ? 'سعر الرزمة كاملة'
            : auction
            ? 'سعر البداية للمجموعة'
            : 'سعر القطعة',
        if (auction) ...['الزيادة الدنيا', 'المدة بالدقائق'],
      ],
      initial: [
        if (!original) '1',
        '',
        if (auction) ...['0.10', '60'],
      ],
      numeric: {0, 1, 2, 3},
      note:
          original
              ? '${assetLabel(item, asset)} • ${units(asset['amount'])} عنصر • رزمة أصلية غير قابلة للتجزئة'
              : assetLabel(item, asset),
    );
    if (fields == null || !mounted) return;
    final i = original ? 0 : 1;
    final count = original ? 1 : whole(fields[0]),
        price = amount(fields[i]),
        step = auction ? amount(fields[i + 1]) : 0,
        minutes = auction ? whole(fields[i + 2]) : 0;
    if (count < 1 ||
        count > max ||
        count > 3456 ||
        price <= 0 ||
        (auction && (step < 1 || minutes < 5 || minutes > 10080))) {
      toast(context, 'راجع الكمية والسعر، ومدة المزاد من 5 إلى 10080 دقيقة');
      return;
    }
    await order(
      context,
      s,
      {
        'op': auction ? 'auction' : 'list',
        'item': item,
        'count': count,
        'price': price,
        if (auction) ...{'step': step, 'minutes': minutes},
      },
      '${assetLabel(item, asset)} ${assetQuantity(item, asset, count)}\n${ork(price)} ${original
          ? 'للرزمة كاملة'
          : auction
          ? 'للمجموعة'
          : 'للقطعة'}',
    );
  }

  Future<void> buy(String id, Fields l, bool auction) async {
    final item = str(l['item']),
        asset = obj(l['asset']),
        original = originalLot(item);
    if (original && asset.isEmpty) {
      toast(context, 'تعذر قراءة بيانات الرزمة');
      return;
    }
    if (l['table'] == true) {
      final f = await ask(
        context,
        'شراء من Shop Table',
        ['عدد الرزم'],
        initial: ['1'],
        numeric: {0},
        note:
            'كل رزمة ${units(asset['amount'])} عنصر • ${ork(units(l['price']))} • المتاح ${l['count']} رزمة',
      );
      if (!mounted || f == null) return;
      final n = whole(f.first);
      if (n < 1 || n > units(l['count'])) {
        toast(context, 'الكمية غير متاحة');
        return;
      }
      await order(
        context,
        s,
        {
          'op': 'buy',
          'id': id,
          'count': n,
          'price': units(l['price']),
          'offer': str(l['offer']),
        },
        'شراء ${n * units(asset['amount'])} × ${assetLabel(item, asset)} • ${ork(n * units(l['price']))}؟\nتصل الرزم إلى بريدك.',
      );
      return;
    }
    if (original && !auction) {
      await order(
        context,
        s,
        {'op': 'buy', 'id': id, 'count': 1, 'price': units(l['price'])},
        'شراء الرزمة الأصلية ${assetLabel(item, asset)} ${assetQuantity(item, asset, 1)}\n${ork(units(l['price']))} للرزمة كاملة؟',
      );
      return;
    }
    final value = units(l['price']),
        minBid = value + (units(l['bids']) > 0 ? units(l['step']) : 0);
    final f = await ask(
      context,
      auction ? 'مزايدة' : 'شراء من ${l['name']}',
      [auction ? 'قيمة المزايدة بالأورك' : 'الكمية'],
      note:
          auction
              ? 'الحد الأدنى ${ork(minBid)} • تُحجز المساحة والمبلغ إلى أن تُزاوَد أو ينتهي المزاد.'
              : 'المتاح ${l['count']} • ${ork(value)} للواحدة',
      initial: [auction ? (minBid / 100).toStringAsFixed(2) : '1'],
      numeric: {0},
    );
    if (!mounted || f == null) return;
    final q = auction ? units(l['count']) : whole(f.first),
        v = auction ? amount(f.first) : value;
    if (q <= 0 || q > units(l['count']) || (auction && v < minBid)) {
      toast(context, 'الكمية أو قيمة العرض غير صحيحة');
      return;
    }
    await order(
      context,
      s,
      {'op': auction ? 'bid' : 'buy', 'id': id, 'count': q, 'price': v},
      "${auction ? 'حجز' : 'شراء'} ${assetLabel(item, asset)} ${assetQuantity(item, asset, q)}\n${ork(auction ? v : v * q)}",
    );
  }

  Widget listings(bool auction) => Watch(
    s,
    'ork/shops',
    (c, shops) => Watch(s, 'ork/market', (c, market) {
      if (!identical(index?.market, market) ||
          !identical(index?.shops, shops)) {
        index = ListingIndex(market, shops);
      }
      final stars = book.list('watch').toSet();
      final matches = index!.select(
        auction: auction,
        owner: owner,
        filter: search.text,
        sort: sort,
      );
      final rows =
          savedOnly
              ? matches
                  .where((e) => stars.contains(e.key))
                  .toList(growable: false)
              : matches;
      return SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: search,
                        textInputAction: TextInputAction.search,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'ابحث عن غرض أو لاعب',
                          prefixIcon: const Icon(Icons.search, size: 21),
                          suffixIcon:
                              search.text.isEmpty
                                  ? null
                                  : IconButton(
                                    tooltip: 'مسح',
                                    onPressed: () => setState(search.clear),
                                    icon: const Icon(Icons.close, size: 18),
                                  ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: savedOnly ? 'عرض الكل' : 'المفضلة فقط',
                      onPressed: () => setState(() => savedOnly = !savedOnly),
                      icon: Icon(
                        savedOnly
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: savedOnly ? accent(c) : white,
                      ),
                    ),
                    PopupMenuButton<ListingOrder>(
                      tooltip: 'ترتيب العروض',
                      initialValue: sort,
                      icon: Icon(
                        Icons.swap_vert_rounded,
                        color: sort == ListingOrder.newest ? white : accent(c),
                      ),
                      onSelected: (v) => setState(() => sort = v),
                      itemBuilder:
                          (_) => const [
                            PopupMenuItem(
                              value: ListingOrder.newest,
                              child: Text('الأحدث أولاً'),
                            ),
                            PopupMenuItem(
                              value: ListingOrder.cheapest,
                              child: Text('السعر من الأقل'),
                            ),
                            PopupMenuItem(
                              value: ListingOrder.perItem,
                              child: Text('الأقل سعراً للقطعة'),
                            ),
                            PopupMenuItem(
                              value: ListingOrder.highest,
                              child: Text('السعر من الأعلى'),
                            ),
                          ],
                    ),
                  ],
                ),
                if (!auction && (shops.isNotEmpty || owner.isNotEmpty)) ...[
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('الكل'),
                          selected: owner.isEmpty,
                          onSelected: (_) => setState(() => owner = ''),
                        ),
                        for (final e in shops.entries)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(start: 7),
                            child: ChoiceChip(
                              label: Text(str(obj(e.value)['name'])),
                              selected: owner == e.key,
                              onSelected:
                                  (v) => setState(() => owner = v ? e.key : ''),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (owner.isNotEmpty)
                    Text(str(obj(shops[owner])['about'], ''), style: soft),
                ],
                gap,
                if (savedOnly &&
                    stars.difference(market.keys.toSet()).isNotEmpty)
                  TextButton.icon(
                    icon: const Icon(
                      Icons.cleaning_services_outlined,
                      size: 18,
                    ),
                    label: const Text('تنظيف المفضلة من العروض غير المتاحة'),
                    onPressed: () async {
                      final missing = stars.difference(market.keys.toSet());
                      if (await confirmAction(
                            c,
                            'تنظيف المفضلة؟',
                            'تنحذف محلياً ${missing.length} روابط ما ظهرت بآخر قائمة عروض عندك. ما يتأثر أي عرض بالسوق.',
                          ) &&
                          c.mounted) {
                        await localSave(
                          c,
                          book.edit((next) {
                            next['watch'] =
                                book
                                    .list('watch')
                                    .where((id) => !missing.contains(id))
                                    .toList();
                          }),
                        );
                      }
                    },
                  ),
                if (rows.isEmpty)
                  Blank(
                    icon:
                        savedOnly
                            ? Icons.star_outline_rounded
                            : Icons.storefront_outlined,
                    title:
                        savedOnly
                            ? 'ماكو عروض مفضلة مطابقة'
                            : 'ماكو عروض مطابقة',
                    detail:
                        savedOnly
                            ? 'اضغط النجمة لعرض كل العروض.'
                            : 'جرّب اسم ثاني أو غيّر المتجر.',
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text('العروض  •  ${rows.length}', style: strong),
                  ),
              ],
            ),
          ),
          SliverList.builder(
            itemCount: rows.length,
            itemBuilder: (c, i) {
              final e = rows[i];
              return KeyedSubtree(
                key: ValueKey(e.key),
                child: listing(e.key, e.value, shops, auction),
              );
            },
          ),
        ],
      );
    }, sliver: true),
    sliver: true,
  );
  Widget listing(String id, Fields l, Fields shops, bool auction) {
    final item = str(l['item']),
        asset = obj(l['asset']),
        original = originalLot(item);
    final table = l['table'] == true;
    final mine = l['owner'] == uid,
        expired =
            auction &&
            units(l['ends']) <= DateTime.now().millisecondsSinceEpoch;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Tile(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: ink,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.all(9),
                  child: ItemTextureImage(
                    itemId: assetId(item, asset),
                    size: 41,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        assetLabel(item, asset),
                        style: strong,
                        textAlign: TextAlign.start,
                      ),
                      Text(
                        auction
                            ? str(l['name'])
                            : '${str(obj(shops[l['owner']])['name'], 'المتجر')} • ${str(l['name'])}',
                        style: soft,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip:
                      book.contains('watch', id)
                          ? 'إزالة من المفضلة'
                          : 'إضافة للمفضلة',
                  onPressed: () => localSave(context, book.toggle('watch', id)),
                  icon: Icon(
                    book.contains('watch', id)
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: book.contains('watch', id) ? accent(context) : muted,
                  ),
                ),
                Tag(
                  table
                      ? '× ${units(asset['amount']) * units(l['count'])}'
                      : assetQuantity(item, asset, l['count']),
                ),
              ],
            ),
            if (table) ...[
              gap,
              Row(
                children: [
                  const Icon(Icons.storefront_outlined, size: 18),
                  const SizedBox(width: 7),
                  const Expanded(child: Text('Shop Table', style: strong)),
                  Flexible(
                    child: Text(
                      '${l['count']} رزمة متاحة',
                      style: soft,
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
              Text(
                'كل عملية: ${units(asset['amount'])} عنصر • التسليم إلى البريد',
                style: soft,
              ),
            ],
            if (original || table) AssetDetails(asset),
            if (perPurchase(l) > 1)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(perItemLabel(l), style: soft),
              ),
            if (auction) ...[
              gap,
              Text(
                'النهاية ${dateTimeLabel(l['ends'])} • ${l['bids']} مزايدة',
                style: soft,
              ),
            ],
            const Divider(height: 24),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              children: [
                Text(
                  '\u2066${ork(units(l['price']))}\u2069${original || table
                      ? ' / رزمة'
                      : auction
                      ? ''
                      : ' / قطعة'}',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: accent(context),
                  ),
                ),
                if (mine)
                  TextButton(
                    onPressed:
                        units(l['bids']) > 0
                            ? null
                            : () => order(
                              context,
                              s,
                              {'op': 'cancel', 'id': id},
                              'سحب العرض وإرجاع الكمية المتبقية إلى المستودع؟',
                            ),
                    child: const Text('سحب العرض'),
                  )
                else
                  FilledButton(
                    onPressed: expired ? null : () => buy(id, l, auction),
                    child: Text(
                      expired
                          ? 'بانتظار التسوية'
                          : auction
                          ? 'زايد'
                          : 'شراء',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget bag(Fields a, bool mail) {
    final stock = obj(a[mail ? 'mail' : 'vault']),
        assets = obj(a['assets']),
        enabled = a['shopStatus'] == 'approved';
    final items = stock.entries.toList();
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                mail
                    ? 'تُستلم الأغراض من الصندوق الأزرق داخل العالم. العداد يشمل حجوزات المزاد.'
                    : 'أودع مواردك من بلوكة المستودع. إنشاء مزاد متاح لكل حساب مرتبط.',
                style: soft,
              ),
              gap,
              if (!mail)
                Watch(
                  s,
                  'bankPulse',
                  (c, p) => Entry(
                    Icons.inventory_2_outlined,
                    !live(p)
                        ? 'الجسر غير متصل حالياً'
                        : p['vaultReady'] == true
                        ? 'خزنة الرزم الأصلية جاهزة'
                        : p['vaultState'] == 'not_configured'
                        ? 'الخزنة تحتاج تهيئة من الإدارة'
                        : p['vaultState'] == 'unloaded_or_damaged'
                        ? 'الخزنة غير محملة أو متضررة'
                        : p['vaultState'] == 'protection_unavailable'
                        ? 'حماية الخزنة غير متاحة'
                        : 'الخزنة الفعلية غير جاهزة حالياً',
                    detail:
                        'أودع رزمة كاملة من يدك داخل اللعبة. عناصر المودات والتطويرات محفوظة؛ لا توجد قائمة أنواع ثابتة.',
                  ),
                ),
              if (mail)
                Entry(
                  Icons.markunread_mailbox_outlined,
                  a['box'] == null
                      ? 'البريد غير مربوط بصندوق بعد'
                      : 'الصندوق الأزرق مرتبط',
                  detail:
                      a['box'] == null
                          ? 'سجّل صندوقك أول مرة داخل العالم. أغراضك تنتظرك هنا.'
                          : str(a['box']),
                ),
              if (!mail && !enabled)
                OutlinedButton.icon(
                  onPressed:
                      a['shopStatus'] == 'pending'
                          ? null
                          : () async {
                            final f = await ask(
                              context,
                              'طلب تصريح متجر',
                              ['اسم المتجر', 'وصف قصير'],
                              lengths: [32, 120],
                            );
                            if (f != null && mounted) {
                              await order(context, s, {
                                'op': 'apply',
                                'name': f.first,
                                'about': f.last,
                              }, 'تقديم متجر ${f.first} للإدارة؟');
                            }
                          },
                  icon: const Icon(Icons.storefront),
                  label: Text(
                    a['shopStatus'] == 'pending'
                        ? 'التصريح قيد المراجعة'
                        : a['shopStatus'] == 'declined'
                        ? 'إعادة طلب تصريح'
                        : 'طلب تصريح متجر',
                  ),
                ),
              if (!mail && enabled) const Tag('متجرك معتمد', emphasis: true),
              gap,
              if (stock.isEmpty)
                Tile(
                  child: Text(
                    mail ? 'ماكو أغراض بالبريد حالياً' : 'المستودع فارغ',
                  ),
                ),
            ],
          ),
        ),
        SliverList.builder(
          itemCount: items.length,
          itemBuilder: (c, i) {
            final e = items[i];
            return Padding(
              key: ValueKey(e.key),
              padding: const EdgeInsets.only(bottom: 8),
              child: Tile(
                child: Column(
                  children: [
                    Row(
                      children: [
                        ItemTextureImage(
                          itemId: assetId(e.key, obj(assets[e.key])),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(assetLabel(e.key, obj(assets[e.key]))),
                        ),
                        Tag(assetQuantity(e.key, obj(assets[e.key]), e.value)),
                      ],
                    ),
                    if (originalLot(e.key)) AssetDetails(obj(assets[e.key])),
                    if (!mail)
                      Wrap(
                        children: [
                          TextButton(
                            onPressed:
                                () => offer(
                                  e.key,
                                  units(e.value),
                                  true,
                                  obj(assets[e.key]),
                                ),
                            child: const Text('إنشاء مزاد'),
                          ),
                          if (enabled)
                            TextButton(
                              onPressed:
                                  () => offer(
                                    e.key,
                                    units(e.value),
                                    false,
                                    obj(assets[e.key]),
                                  ),
                              child: const Text('عرض للبيع'),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        if (mail)
          SliverToBoxAdapter(
            child: Column(
              children: [
                for (final h in obj(a['holds']).values)
                  Entry(
                    Icons.lock_clock,
                    'حجز مزاد • ${assetLabel(str(obj(h)['item']), obj(obj(h)['asset']))}',
                    detail: ork(units(obj(h)['price'])),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget history() => Watch(
    s,
    'orkHistory/$uid',
    (c, all) {
      final rows = newest(all);
      if (rows.isEmpty) {
        return const SliverToBoxAdapter(
          child: Blank(
            icon: Icons.receipt_long_outlined,
            title: 'سجلك فارغ',
            detail: 'ستظهر عمليات المحفظة هنا.',
          ),
        );
      }
      return SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (c, i) => receipt(obj(rows[i].value)),
      );
    },
    limit: 60,
    sliver: true,
  );
  Widget receipt(Fields l) {
    const labels = {
      'link': 'ربط حساب اللعبة',
      'mint': 'تحويل موارد',
      'send': 'تحويل صادر',
      'receive': 'تحويل وارد',
      'deposit': 'إيداع مستودع',
      'vault': 'استرجاع سلعة',
      'mail': 'استلام بريد',
      'buy': 'شراء',
      'sell': 'بيع',
      'list': 'عرض للبيع',
      'auction': 'مزاد',
      'hold': 'حجز مزاد',
      'released': 'تحرير الحجز',
      'return': 'إرجاع سلعة',
      'permit': 'تصريح متجر',
      'decline': 'إيقاف تصريح',
      'freeze': 'تجميد',
      'thaw': 'فك التجميد',
      'cancel': 'إلغاء معاملة',
    };
    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(labels[l['kind']] ?? str(l['kind'])),
          subtitle: Text('${dateTimeLabel(l['at'])}\n${l['ref']}', style: soft),
          trailing: Text(
            units(l['value']) == 0 ? '' : ork(units(l['value'])),
            textDirection: TextDirection.ltr,
          ),
          onTap:
              () => showDialog<void>(
                context: context,
                builder:
                    (d) => AlertDialog(
                      title: Text(str(l['ref'])),
                      content: SelectableText(
                        'الرصيد بعد العملية ${ork(units(l['balance']))}\n${assetLabel(str(l['item'], ''), obj(l['asset']))} ${units(l['count']) == 0 ? '' : assetQuantity(str(l['item']), obj(l['asset']), l['count'])}\n${str(l['other'], '')}',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(d),
                          child: const Text('إغلاق'),
                        ),
                      ],
                    ),
              ),
        ),
        const Divider(height: 1),
      ],
    );
  }

  @override
  Widget build(BuildContext c) => Watch(
    s,
    'ork/accounts/$uid',
    (c, a) => CustomScrollView(
      key: const PageStorageKey('market'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: inset,
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (a.isEmpty)
                      Tile(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text('محفظة أورك', style: strong),
                            gap,
                            const Text(
                              'اربط لاعبك من الصرّاف حتى تقدر تشتري وتبيع. كل 20 دايموند أو 10 سبائك نذرايت تساوي أورك واحد.',
                            ),
                            gap,
                            FilledButton.icon(
                              onPressed: () => pairAccount(c, s),
                              icon: const Icon(Icons.link),
                              label: const Text('ربط الحساب'),
                            ),
                          ],
                        ),
                      )
                    else
                      WalletCard(
                        a,
                        storage: book,
                        onSend: transfer,
                        onMail: () => choose(2),
                      ),
                    if (a['pending'] != null)
                      Text(
                        'معاملة داخل اللعبة قيد التأكيد • ${obj(a['pending'])['ref']}',
                        style: soft,
                      ),
                    gap,
                    Watch(
                      s,
                      'ork/results/$uid',
                      (c, r) =>
                          r.isEmpty
                              ? const SizedBox.shrink()
                              : Text(
                                'آخر طلب • ${r['message']} • ${clock(r['at'])}',
                                style: TextStyle(
                                  color: r['ok'] == true ? muted : crimson,
                                  fontSize: 12,
                                ),
                              ),
                    ),
                    Watch(
                      s,
                      'orkQueue/$uid',
                      (c, q) =>
                          q.isEmpty
                              ? const SizedBox.shrink()
                              : const Text(
                                'بانتظار معالجة الجسر…',
                                style: soft,
                              ),
                    ),
                    gap,
                    SectionStrip(
                      index: tab,
                      select: choose,
                      labels: const [
                        'المتاجر',
                        'المزاد',
                        'بريدي',
                        'مستودعي',
                        'السجل',
                      ],
                    ),
                    gap,
                  ],
                ),
              ),
              if (tab < 2)
                KeyedSubtree(key: ValueKey(tab), child: listings(tab == 1))
              else if (a.isEmpty)
                const SliverToBoxAdapter(
                  child: Blank(
                    icon: Icons.link,
                    title: 'اربط حساب اللعبة',
                    detail: 'استخدم زر ربط الحساب أعلى الصفحة.',
                  ),
                )
              else if (tab == 4) ...[
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Panel([
                        Entry(
                          Icons.shopping_bag_outlined,
                          'المشتريات • ${units(a['bought'])}',
                          detail: ork(units(a['spent'])),
                        ),
                        Entry(
                          Icons.storefront_outlined,
                          'المبيعات • ${units(a['sold'])}',
                          detail: ork(units(a['revenue'])),
                        ),
                      ]),
                      gap,
                      const Text('آخر 60 حركة', style: soft),
                    ],
                  ),
                ),
                history(),
              ] else
                bag(a, tab == 2),
            ],
          ),
        ),
      ],
    ),
  );
}

class BankOffice extends StatelessWidget {
  final Store s;
  const BankOffice(this.s, {super.key});
  @override
  Widget build(BuildContext c) => ListView(
    padding: inset,
    children: [
      const Heading(
        'تصاريح المتاجر',
        'الموافقة تسمح بعرض السلع المودعة في المستودع',
      ),
      Watch(
        s,
        'ork/permits',
        (c, all) => Column(
          children: [
            if (all.isEmpty) const Text('ماكو طلبات'),
            for (final e in all.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Tile(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${obj(e.value)['name']} • ${obj(e.value)['owner']}',
                        style: strong,
                      ),
                      Text(str(obj(e.value)['about'])),
                      Text(
                        {
                              'pending': 'بانتظار القرار',
                              'approved': 'معتمد',
                              'declined': 'غير معتمد',
                            }[obj(e.value)['status']] ??
                            '',
                        style: soft,
                      ),
                      Wrap(
                        children: [
                          for (final yes in [true, false])
                            TextButton(
                              onPressed:
                                  () => order(
                                    c,
                                    s,
                                    {'op': 'permit', 'yes': yes, 'to': e.key},
                                    yes
                                        ? 'منح التصريح؟'
                                        : 'إيقاف المتجر وإرجاع السلع المعروضة؟',
                                  ),
                              child: Text(yes ? 'موافقة' : 'رفض أو إيقاف'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      gap,
      const Heading(
        'عمليات معلّقة',
        'لا تكرر التسليم إذا انقطع الجسر. راجع رقم العملية وسجل العالم.',
      ),
      Watch(
        s,
        'ork/reviews',
        (c, rows) => Column(
          children: [
            if (rows.isEmpty) const Text('لا توجد عمليات معلقة'),
            for (final op in rows.values)
              ListTile(
                title: Text('${obj(op)['name']} • ${obj(op)['kind']}'),
                subtitle: SelectableText(
                  '${obj(op)['ref']} • ${obj(op)['item']} × ${obj(op)['count']}',
                ),
              ),
          ],
        ),
      ),
      gap,
      const Text('إدارة المحافظ', style: strong),
      Watch(
        s,
        'playerNames',
        (c, names) => Column(
          children: [
            for (final e in names.entries)
              ListTile(
                title: Text(str(e.value)),
                trailing: PopupMenuButton<bool>(
                  onSelected:
                      (v) => order(c, s, {
                        'op': 'freeze',
                        'yes': v,
                        'to': e.key,
                      }, '${v ? 'تجميد' : 'فك تجميد'} محفظة ${e.value}؟'),
                  itemBuilder:
                      (_) => const [
                        PopupMenuItem(value: true, child: Text('تجميد')),
                        PopupMenuItem(value: false, child: Text('فك التجميد')),
                      ],
                ),
              ),
          ],
        ),
      ),
      Watch(
        s,
        'ork/results/${s.uid}',
        (c, r) => Text(str(r['message'], ''), style: soft),
      ),
    ],
  );
}
