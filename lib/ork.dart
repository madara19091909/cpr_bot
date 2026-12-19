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

bool live(Fields pulse) {
  final age = DateTime.now().millisecondsSinceEpoch - units(pulse['at']);
  return pulse['version'] == 3 && age >= -15000 && age < 30000;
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

class WalletCard extends StatelessWidget {
  final Fields account;
  final VoidCallback? onSend;
  const WalletCard(this.account, {super.key, this.onSend});
  @override
  Widget build(BuildContext c) {
    final held = holds(account);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xff693138)),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xff522129), Color(0xff24181b), Color(0xff161417)],
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            const Positioned(
              left: -26,
              top: -25,
              child: Icon(
                Icons.hexagon_outlined,
                color: Color(0x12ffffff),
                size: 158,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(19),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'الرصيد المتاح',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (account['frozen'] == true)
                        const Tag('موقوفة')
                      else
                        const Text(
                          'أورك',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        ork(units(account['balance']) - held),
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 33,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    'محجوز للمزادات • \u2066${ork(held)}\u2069',
                    style: const TextStyle(
                      color: Color(0xffe0c5ca),
                      fontSize: 12,
                    ),
                  ),
                  gap,
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'البريد  ${slots(account)} من 54',
                          style: strong,
                        ),
                      ),
                      if (onSend != null)
                        FilledButton.icon(
                          onPressed: account['frozen'] == true ? null : onSend,
                          icon: const Icon(Icons.north_east, size: 18),
                          label: const Text('تحويل'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MarketPage extends StatefulWidget {
  final Store store;
  const MarketPage(this.store, {super.key});
  @override
  State<MarketPage> createState() => _MarketState();
}

class _MarketState extends State<MarketPage> {
  Store get s => widget.store;
  late final uid = s.uid;
  int tab = 0;
  String filter = '', owner = '';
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

  Future<void> offer(String item, int max, bool auction) async {
    final fields = await ask(
      context,
      auction ? 'مزاد جديد' : 'عرض في متجري',
      [
        'الكمية • المتاح $max',
        auction ? 'سعر البداية للمجموعة' : 'سعر القطعة',
        if (auction) ...['الزيادة الدنيا', 'المدة بالدقائق'],
      ],
      initial: [
        '1',
        '',
        if (auction) ...['0.10', '60'],
      ],
      numeric: {0, 1, 2, 3},
      note: item.replaceAll('_', ' '),
    );
    if (fields == null || !mounted) return;
    final count = whole(fields[0]),
        price = amount(fields[1]),
        step = auction ? amount(fields[2]) : 0,
        minutes = auction ? whole(fields[3]) : 0;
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
      '$item × $count\n${ork(price)} ${auction ? 'للمجموعة • $minutes دقيقة' : 'للقطعة'}',
    );
  }

  Future<void> buy(String id, Fields l, bool auction) async {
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
      "${auction ? 'حجز' : 'شراء'} ${l['item']} × $q\n${ork(auction ? v : v * q)}",
    );
  }

  Widget listings(bool auction) => Watch(
    s,
    'ork/shops',
    (c, shops) => Watch(s, 'ork/market', (c, market) {
      final rows =
          newest(market).where((e) {
            final l = obj(e.value);
            return (l['ends'] != null) == auction &&
                (owner.isEmpty || l['owner'] == owner) &&
                '${l['item']} ${l['name']} ${obj(shops[l['owner']])['name']}'
                    .replaceAll('_', ' ')
                    .toLowerCase()
                    .contains(filter.toLowerCase().trim());
          }).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            onChanged: (v) => setState(() => filter = v),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'ابحث عن سلعة أو لاعب',
            ),
          ),
          if (!auction && shops.isNotEmpty) ...[
            gap,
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
          if (rows.isEmpty)
            const Tile(child: Text('لا توجد عروض مطابقة حالياً.')),
          for (final e in rows) listing(e.key, obj(e.value), shops, auction),
        ],
      );
    }),
  );
  Widget listing(String id, Fields l, Fields shops, bool auction) {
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
                ItemTextureImage(itemId: str(l['item']), size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(str(l['item']).replaceAll('_', ' '), style: strong),
                      Text(
                        auction
                            ? str(l['name'])
                            : '${obj(shops[l['owner']])['name']} • ${l['name']}',
                        style: soft,
                      ),
                    ],
                  ),
                ),
                Tag('× ${l['count']}'),
              ],
            ),
            if (auction) ...[
              gap,
              Text(
                'النهاية ${dateTimeLabel(l['ends'])} • ${l['bids']} مزايدة',
                style: soft,
              ),
            ],
            gap,
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              children: [
                Text(
                  '${ork(units(l['price']))}${auction ? '' : ' / قطعة'}',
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
        enabled = a['shopStatus'] == 'approved';
    return Column(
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
          Entry(
            Icons.inventory_2_outlined,
            'قائمة الموارد المدعومة',
            detail: '${allowedGoods.length} نوعاً في هذا الإصدار',
            onTap: catalog,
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
            child: Text(mail ? 'ماكو أغراض بالبريد حالياً' : 'المستودع فارغ'),
          ),
        for (final e in stock.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Tile(
              child: Column(
                children: [
                  Row(
                    children: [
                      ItemTextureImage(itemId: e.key),
                      const SizedBox(width: 12),
                      Expanded(child: Text(e.key.replaceAll('_', ' '))),
                      Tag('× ${e.value}'),
                    ],
                  ),
                  if (!mail)
                    Wrap(
                      children: [
                        TextButton(
                          onPressed: () => offer(e.key, units(e.value), true),
                          child: const Text('إنشاء مزاد'),
                        ),
                        if (enabled)
                          TextButton(
                            onPressed:
                                () => offer(e.key, units(e.value), false),
                            child: const Text('عرض للبيع'),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        if (mail)
          for (final h in obj(a['holds']).values)
            Entry(
              Icons.lock_clock,
              'حجز مزاد • ${obj(h)['item']}',
              detail: ork(units(obj(h)['price'])),
            ),
      ],
    );
  }

  void catalog() {
    openPage(
      context,
      'موارد المستودع',
      ListView.builder(
        padding: inset,
        itemCount: allowedGoods.length + 1,
        itemBuilder: (c, i) {
          if (i == 0) {
            return const Heading(
              'العناصر المدعومة',
              'الموارد العادية التي تتكدس إلى 64 فقط. لا تودع عنصراً مسمّى أو معدلاً. اختره في يدك داخل اللعبة وافتح المستودع.',
            );
          }
          final id = allowedGoods[i - 1];
          return ListTile(
            leading: ItemTextureImage(itemId: id),
            title: Text(id.replaceAll('_', ' ')),
            subtitle: Text('minecraft:$id', style: soft),
          );
        },
      ),
    );
  }

  Widget history() => Watch(
    s,
    'orkHistory/$uid',
    (c, all) =>
        Column(children: [for (final e in newest(all)) receipt(obj(e.value))]),
    limit: 60,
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
                        'الرصيد بعد العملية ${ork(units(l['balance']))}\n${str(l['item'], '')} ${units(l['count']) == 0 ? '' : '× ${l['count']}'}\n${str(l['other'], '')}',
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
    (c, a) => ListView(
      key: const PageStorageKey('market'),
      padding: inset,
      children: [
        if (a.isEmpty)
          Tile(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('محفظة أورك', style: strong),
                gap,
                const Text(
                  'اربط حسابك من صراف اللعبة لبدء التداول. كل 20 دايموند أو 10 سبائك نذرايت تساوي أورك واحد.',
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
          WalletCard(a, onSend: transfer),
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
                  : const Text('بانتظار معالجة الجسر…', style: soft),
        ),
        gap,
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final e
                  in [
                    'المتاجر',
                    'المزاد',
                    'بريدي',
                    'مستودعي',
                    'السجل',
                  ].asMap().entries)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 7),
                  child: ChoiceChip(
                    showCheckmark: false,
                    label: Text(e.value),
                    selected: tab == e.key,
                    onSelected:
                        (_) => setState(() {
                          tab = e.key;
                          filter = '';
                          owner = '';
                        }),
                  ),
                ),
            ],
          ),
        ),
        gap,
        if (tab < 2)
          KeyedSubtree(key: ValueKey(tab), child: listings(tab == 1))
        else if (a.isEmpty)
          const Text('هذا القسم يحتاج حساباً مرتبطاً')
        else if (tab == 4) ...[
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
          history(),
        ] else
          bag(a, tab == 2),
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

// Matches the bridge whitelist. Inventory checks are enforced by the bridge.
const allowedGoods = <String>[
  'acacia_log',
  'acacia_planks',
  'amethyst_shard',
  'ancient_debris',
  'apple',
  'bamboo',
  'beetroot',
  'birch_log',
  'birch_planks',
  'black_concrete',
  'black_wool',
  'blaze_rod',
  'bone',
  'book',
  'bread',
  'bricks',
  'carrot',
  'charcoal',
  'cherry_log',
  'cherry_planks',
  'clay',
  'coal',
  'cobbled_deepslate',
  'cobblestone',
  'copper_ingot',
  'crying_obsidian',
  'dark_oak_log',
  'dark_oak_planks',
  'deepslate',
  'diamond',
  'diamond_block',
  'dirt',
  'emerald',
  'emerald_block',
  'end_rod',
  'glass',
  'glowstone_dust',
  'gold_block',
  'gold_ingot',
  'gold_nugget',
  'golden_apple',
  'golden_carrot',
  'gravel',
  'gunpowder',
  'honeycomb',
  'iron_block',
  'iron_ingot',
  'iron_nugget',
  'jungle_log',
  'jungle_planks',
  'lantern',
  'lapis_lazuli',
  'leather',
  'netherite_block',
  'netherite_ingot',
  'oak_log',
  'oak_planks',
  'obsidian',
  'paper',
  'potato',
  'quartz',
  'raw_copper',
  'raw_gold',
  'raw_iron',
  'redstone',
  'redstone_block',
  'rotten_flesh',
  'sand',
  'sandstone',
  'slime_ball',
  'snow_block',
  'spruce_log',
  'spruce_planks',
  'stone',
  'stone_bricks',
  'string',
  'sugar_cane',
  'terracotta',
  'torch',
  'wheat',
  'white_concrete',
  'white_wool',
];
