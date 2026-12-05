import 'package:flutter/material.dart';
import 'db.dart';
import 'ui.dart';

// ───────────────────────── لوحة التحكم ─────────────────────────
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  Future<Map<String, dynamic>> _load() async {
    return {
      'products': await DB.sum('SELECT COUNT(*) FROM products'),
      'value': await DB.sum('SELECT SUM(s.qty*p.cost) FROM stock s JOIN products p ON p.id=s.product_id'),
      'recv': await DB.sum("SELECT SUM(amount-paid) FROM debts WHERE kind='receivable'"),
      'pay': await DB.sum("SELECT SUM(amount-paid) FROM debts WHERE kind='payable'"),
      'inc': await DB.sum("SELECT SUM(amount) FROM cash WHERE type='income'"),
      'exp': await DB.sum("SELECT SUM(amount) FROM cash WHERE type='expense'"),
      'clients': await DB.sum('SELECT COUNT(*) FROM partners'),
      'low': await DB.q('SELECT p.name, p.min_qty, p.unit, COALESCE(SUM(s.qty),0) q FROM products p LEFT JOIN stock s ON s.product_id=p.id GROUP BY p.id HAVING q<=p.min_qty ORDER BY q'),
    };
  }

  Widget _card(String title, String value, {String? img, IconData? icon, Color color = kInk}) {
    return Container(
      width: 270,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        if (img != null)
          Image.asset(img, width: 56, height: 56)
        else
          Container(width: 56, height: 56, decoration: BoxDecoration(color: kBg, borderRadius: BorderRadius.circular(8)), child: Icon(icon, color: color, size: 30)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color)),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _load(),
      builder: (c, s) {
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final d = s.data!;
        final low = d['low'] as List<Rec>;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Image.asset('assets/icons/dashboard.png', width: 44, height: 44), const SizedBox(width: 12), const Text('لوحة التحكم', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: kInk))]),
            const SizedBox(height: 16),
            Wrap(spacing: 14, runSpacing: 14, children: [
              _card('عدد المنتجات', fmt(d['products']), img: 'assets/icons/products.png'),
              _card('قيمة المخزون (بالتكلفة)', fmt(d['value']), img: 'assets/icons/warehouse.png'),
              _card('ديون لنا (على العملاء)', fmt(d['recv']), img: 'assets/icons/income.png', color: kGreen),
              _card('ديون علينا (للموردين)', fmt(d['pay']), img: 'assets/icons/debts.png', color: kRed),
              _card('إجمالي الإيرادات', fmt(d['inc']), img: 'assets/icons/income.png', color: kGreen),
              _card('إجمالي المصروفات', fmt(d['exp']), img: 'assets/icons/debts.png', color: kRed),
              _card('رصيد الصندوق', fmt(n(d['inc']) - n(d['exp'])), img: 'assets/icons/cash.png'),
              _card('العملاء والموردون', fmt(d['clients']), img: 'assets/icons/partners.png'),
            ]),
            const SizedBox(height: 28),
            const Text('تنبيهات نقص المخزون', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: kInk)),
            const SizedBox(height: 8),
            if (low.isEmpty)
              const Text('كل المنتجات فوق حد الطلب الأدنى.', style: TextStyle(color: Colors.black54))
            else
              for (final r in low)
                Card(
                  elevation: 0,
                  color: Colors.white,
                  child: ListTile(
                    leading: const Icon(Icons.warning_amber_rounded, color: kRed),
                    title: Text('${r['name']}'),
                    trailing: Text('المتوفر ${fmt(r['q'])} ${r['unit'] ?? ''} (الحد الأدنى ${fmt(r['min_qty'])})', style: const TextStyle(color: kRed)),
                  ),
                ),
          ]),
        );
      },
    );
  }
}

// ───────────────────────── المنتجات ─────────────────────────
Widget productsPage() => ListPage(
      title: 'المنتجات', icon: 'products',
      load: () => DB.q('SELECT p.*, COALESCE((SELECT SUM(qty) FROM stock WHERE product_id=p.id),0) q FROM products p ORDER BY p.name'),
      actions: (c, r) => [FilledButton.icon(onPressed: () => _productForm(c, null, r), icon: const Icon(Icons.add), label: const Text('منتج جديد'))],
      item: (c, m, r) {
        final low = n(m['q']) <= n(m['min_qty']);
        return ListTile(
          leading: Image.asset('assets/icons/products.png', width: 40, height: 40),
          title: Text('${m['name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('الرمز: ${m['sku'] ?? '-'}   |   تكلفة ${fmt(m['cost'])}   |   بيع ${fmt(m['price'])}'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('${fmt(m['q'])} ${m['unit'] ?? ''}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: low ? kRed : kGreen)),
            IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _productForm(c, m, r)),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: kRed),
              onPressed: () async {
                if (await confirm(c, 'حذف المنتج "${m['name']}" وكل حركاته؟')) {
                  await DB.db.delete('stock', where: 'product_id=?', whereArgs: [m['id']]);
                  await DB.db.delete('movements', where: 'product_id=?', whereArgs: [m['id']]);
                  await DB.db.delete('products', where: 'id=?', whereArgs: [m['id']]);
                  r();
                }
              },
            ),
          ]),
        );
      },
    );

Future<void> _productForm(BuildContext c, Rec? m, VoidCallback r) => showForm(
      c,
      m == null ? 'منتج جديد' : 'تعديل منتج',
      [
        F('name', 'اسم المنتج', init: '${m?['name'] ?? ''}'),
        F('sku', 'الرمز / الباركود', init: '${m?['sku'] ?? ''}'),
        F('unit', 'الوحدة', init: '${m?['unit'] ?? 'قطعة'}'),
        F('cost', 'سعر التكلفة', num: true, init: '${m?['cost'] ?? 0}'),
        F('price', 'سعر البيع', num: true, init: '${m?['price'] ?? 0}'),
        F('min', 'حد الطلب الأدنى', num: true, init: '${m?['min_qty'] ?? 0}'),
      ],
      (v) async {
        if (v['name']!.isEmpty) throw Exception('اسم المنتج مطلوب');
        final data = {'name': v['name'], 'sku': v['sku'], 'unit': v['unit'], 'cost': parseNum(v['cost']!), 'price': parseNum(v['price']!), 'min_qty': parseNum(v['min']!)};
        if (m == null) {
          await DB.db.insert('products', data);
        } else {
          await DB.db.update('products', data, where: 'id=?', whereArgs: [m['id']]);
        }
        r();
      },
    );

// ───────────────────────── المخازن ─────────────────────────
Widget warehousesPage() => ListPage(
      title: 'المخازن والمستودعات', icon: 'warehouse',
      load: () => DB.q('SELECT w.*, (SELECT COUNT(*) FROM stock WHERE warehouse_id=w.id AND qty>0) items, COALESCE((SELECT SUM(s.qty*p.cost) FROM stock s JOIN products p ON p.id=s.product_id WHERE s.warehouse_id=w.id),0) val FROM warehouses w ORDER BY w.name'),
      actions: (c, r) => [FilledButton.icon(onPressed: () => _whForm(c, null, r), icon: const Icon(Icons.add), label: const Text('مخزن جديد'))],
      item: (c, m, r) => ListTile(
        leading: Image.asset('assets/icons/warehouse.png', width: 40, height: 40),
        title: Text('${m['name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('الموقع: ${(m['location'] ?? '').toString().isEmpty ? '-' : m['location']}   |   أصناف: ${m['items']}   |   القيمة: ${fmt(m['val'])}'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _whForm(c, m, r)),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: kRed),
            onPressed: () async {
              final has = await DB.sum('SELECT COUNT(*) FROM stock WHERE warehouse_id=? AND qty>0', [m['id']]);
              if (!c.mounted) return;
              if (has > 0) {
                ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('لا يمكن حذف مخزن يحتوي على بضاعة. انقلها أولاً.')));
                return;
              }
              if (await confirm(c, 'حذف المخزن "${m['name']}"؟')) {
                await DB.db.delete('stock', where: 'warehouse_id=?', whereArgs: [m['id']]);
                await DB.db.delete('warehouses', where: 'id=?', whereArgs: [m['id']]);
                r();
              }
            },
          ),
        ]),
      ),
    );

Future<void> _whForm(BuildContext c, Rec? m, VoidCallback r) => showForm(
      c,
      m == null ? 'مخزن جديد' : 'تعديل مخزن',
      [F('name', 'اسم المخزن', init: '${m?['name'] ?? ''}'), F('loc', 'الموقع', init: '${m?['location'] ?? ''}')],
      (v) async {
        if (v['name']!.isEmpty) throw Exception('اسم المخزن مطلوب');
        final data = {'name': v['name'], 'location': v['loc']};
        if (m == null) {
          await DB.db.insert('warehouses', data);
        } else {
          await DB.db.update('warehouses', data, where: 'id=?', whereArgs: [m['id']]);
        }
        r();
      },
    );

// ───────────────────────── حركة المخزون ─────────────────────────
const _typeNames = {'in': 'استلام', 'out': 'صرف', 'transfer_in': 'تحويل (وارد)', 'transfer_out': 'تحويل (صادر)'};

Widget movementsPage() => ListPage(
      title: 'حركة المخزون', icon: 'movements',
      load: () => DB.q('SELECT m.*, p.name pname, w.name wname, pa.name paname FROM movements m LEFT JOIN products p ON p.id=m.product_id LEFT JOIN warehouses w ON w.id=m.warehouse_id LEFT JOIN partners pa ON pa.id=m.partner_id ORDER BY m.id DESC LIMIT 500'),
      actions: (c, r) => [
        FilledButton.icon(onPressed: () => _moveForm(c, 'in', r), icon: const Icon(Icons.download), label: const Text('استلام')),
        FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: kAmber, foregroundColor: Colors.black), onPressed: () => _moveForm(c, 'out', r), icon: const Icon(Icons.upload), label: const Text('صرف')),
        OutlinedButton.icon(onPressed: () => _moveForm(c, 'transfer', r), icon: const Icon(Icons.compare_arrows), label: const Text('تحويل')),
      ],
      item: (c, m, r) {
        final t = '${m['type']}';
        final plus = t == 'in' || t == 'transfer_in';
        return ListTile(
          leading: Image.asset('assets/icons/movements.png', width: 40, height: 40),
          title: Text('${m['pname']} — ${_typeNames[t]}'),
          subtitle: Text('${m['wname']}   |   ${m['paname'] ?? ''}   |   ${m['date']}   ${m['note'] ?? ''}'),
          trailing: Text('${plus ? '+' : '-'}${fmt(m['qty'])}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: plus ? kGreen : kRed)),
        );
      },
    );

Future<void> _moveForm(BuildContext c, String type, VoidCallback r) async {
  final prods = {for (final p in await DB.q('SELECT id,name FROM products ORDER BY name')) '${p['id']}': '${p['name']}'};
  final whs = {for (final w in await DB.q('SELECT id,name FROM warehouses ORDER BY name')) '${w['id']}': '${w['name']}'};
  final ptype = type == 'out' ? 'client' : 'supplier';
  final parts = {'': 'بدون', for (final p in await DB.q('SELECT id,name FROM partners WHERE type=? ORDER BY name', [ptype])) '${p['id']}': '${p['name']}'};
  if (!c.mounted) return;
  if (prods.isEmpty || whs.isEmpty) {
    ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('أضف منتجاً ومخزناً أولاً.')));
    return;
  }
  if (type == 'transfer') {
    await showForm(c, 'تحويل بين المخازن', [
      F('p', 'المنتج', opts: prods),
      F('from', 'من مخزن', opts: whs),
      F('to', 'إلى مخزن', opts: whs),
      const F('qty', 'الكمية', num: true),
      const F('note', 'ملاحظة'),
    ], (v) async {
      await DB.transfer(pid: int.parse(v['p']!), from: int.parse(v['from']!), to: int.parse(v['to']!), qty: parseNum(v['qty']!), note: v['note']!);
      r();
    });
    return;
  }
  await showForm(c, type == 'in' ? 'استلام بضاعة' : 'صرف بضاعة', [
    F('p', 'المنتج', opts: prods),
    F('w', 'المخزن', opts: whs),
    const F('qty', 'الكمية', num: true),
    F('price', type == 'in' ? 'سعر الشراء للوحدة' : 'سعر البيع للوحدة', num: true, init: '0'),
    F('partner', type == 'in' ? 'المورد' : 'العميل', opts: parts),
    const F('paid', 'المبلغ المدفوع الآن (الباقي يسجل دين)', num: true, init: '0'),
    const F('note', 'ملاحظة'),
  ], (v) async {
    await DB.move(
      pid: int.parse(v['p']!),
      wid: int.parse(v['w']!),
      type: type,
      qty: parseNum(v['qty']!),
      price: parseNum(v['price']!),
      partner: v['partner']!.isEmpty ? null : int.parse(v['partner']!),
      paid: parseNum(v['paid']!),
      note: v['note']!,
    );
    r();
  });
}

// ───────────────────────── العملاء والموردون ─────────────────────────
Widget partnersPage() => ListPage(
      title: 'العملاء والموردون', icon: 'partners',
      load: () => DB.q('SELECT pa.*, COALESCE((SELECT SUM(amount-paid) FROM debts WHERE partner_id=pa.id),0) bal FROM partners pa ORDER BY pa.type, pa.name'),
      actions: (c, r) => [FilledButton.icon(onPressed: () => _partnerForm(c, null, r), icon: const Icon(Icons.person_add_alt), label: const Text('إضافة'))],
      item: (c, m, r) => ListTile(
        leading: Image.asset('assets/icons/partners.png', width: 40, height: 40),
        title: Text('${m['name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${m['type'] == 'client' ? 'عميل' : 'مورد'}   |   ${m['phone'] ?? ''}   |   الرصيد المستحق: ${fmt(m['bal'])}'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _partnerForm(c, m, r)),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: kRed),
            onPressed: () async {
              if (n(m['bal']) > 0) {
                ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('عليه رصيد غير مسدد. سدده أولاً.')));
                return;
              }
              if (await confirm(c, 'حذف "${m['name']}"؟')) {
                await DB.db.delete('partners', where: 'id=?', whereArgs: [m['id']]);
                r();
              }
            },
          ),
        ]),
      ),
    );

Future<void> _partnerForm(BuildContext c, Rec? m, VoidCallback r) => showForm(
      c,
      m == null ? 'إضافة عميل / مورد' : 'تعديل',
      [
        F('type', 'النوع', opts: const {'client': 'عميل', 'supplier': 'مورد'}, init: '${m?['type'] ?? 'client'}'),
        F('name', 'الاسم', init: '${m?['name'] ?? ''}'),
        F('phone', 'الهاتف', init: '${m?['phone'] ?? ''}'),
      ],
      (v) async {
        if (v['name']!.isEmpty) throw Exception('الاسم مطلوب');
        final data = {'type': v['type'], 'name': v['name'], 'phone': v['phone']};
        if (m == null) {
          await DB.db.insert('partners', data);
        } else {
          await DB.db.update('partners', data, where: 'id=?', whereArgs: [m['id']]);
        }
        r();
      },
    );

// ───────────────────────── الديون ─────────────────────────
Widget debtsPage() => ListPage(
      title: 'الديون', icon: 'debts',
      load: () => DB.q('SELECT d.*, pa.name pname FROM debts d LEFT JOIN partners pa ON pa.id=d.partner_id ORDER BY (d.amount-d.paid<=0.001), d.id DESC'),
      actions: (c, r) => [FilledButton.icon(onPressed: () => _debtForm(c, r), icon: const Icon(Icons.add), label: const Text('دين يدوي'))],
      item: (c, m, r) {
        final rem = n(m['amount']) - n(m['paid']);
        final recv = m['kind'] == 'receivable';
        final done = rem <= 0.001;
        return ListTile(
          leading: Image.asset(recv ? 'assets/icons/income.png' : 'assets/icons/debts.png', width: 40, height: 40),
          title: Text('${m['pname'] ?? '-'} — ${recv ? 'لنا عنده' : 'علينا له'}'),
          subtitle: Text('الإجمالي ${fmt(m['amount'])}   |   المسدد ${fmt(m['paid'])}   |   ${m['date']}   ${m['note'] ?? ''}'),
          trailing: done
              ? const Chip(label: Text('مسدد'))
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(fmt(rem), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: recv ? kGreen : kRed)),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: () => showForm(c, 'تسديد دفعة', [F('amt', 'المبلغ', num: true, init: '$rem')], (v) async {
                      final a = parseNum(v['amt']!);
                      if (a <= 0 || a > rem + 0.001) throw Exception('المبلغ غير صحيح (المتبقي ${fmt(rem)})');
                      await DB.db.transaction((t) async {
                        await t.rawUpdate('UPDATE debts SET paid=paid+? WHERE id=?', [a, m['id']]);
                        await t.insert('cash', {'type': recv ? 'income' : 'expense', 'amount': a, 'note': 'تسديد دين - ${m['pname']}', 'date': nowStr()});
                      });
                      r();
                    }),
                    child: const Text('تسديد'),
                  ),
                ]),
        );
      },
    );

Future<void> _debtForm(BuildContext c, VoidCallback r) async {
  final parts = {for (final p in await DB.q('SELECT id,name FROM partners ORDER BY name')) '${p['id']}': '${p['name']}'};
  if (!c.mounted) return;
  if (parts.isEmpty) {
    ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('أضف عميلاً أو مورداً أولاً.')));
    return;
  }
  await showForm(c, 'دين يدوي', [
    F('kind', 'النوع', opts: const {'receivable': 'لنا عند العميل', 'payable': 'علينا للمورد'}),
    F('partner', 'الطرف', opts: parts),
    const F('amt', 'المبلغ', num: true),
    const F('note', 'ملاحظة'),
  ], (v) async {
    final a = parseNum(v['amt']!);
    if (a <= 0) throw Exception('أدخل مبلغاً صحيحاً');
    await DB.db.insert('debts', {'partner_id': int.parse(v['partner']!), 'kind': v['kind'], 'amount': a, 'paid': 0, 'date': nowStr(), 'note': v['note']});
    r();
  });
}

// ───────────────────────── الصندوق ─────────────────────────
Widget cashPage() => ListPage(
      title: 'الصندوق (الإيرادات والمصروفات)', icon: 'cash',
      load: () => DB.q('SELECT * FROM cash ORDER BY id DESC LIMIT 500'),
      actions: (c, r) => [
        FilledButton.icon(onPressed: () => _cashForm(c, 'income', r), icon: const Icon(Icons.add), label: const Text('إيراد')),
        FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: kRed), onPressed: () => _cashForm(c, 'expense', r), icon: const Icon(Icons.remove), label: const Text('مصروف')),
      ],
      item: (c, m, r) {
        final inc = m['type'] == 'income';
        return ListTile(
          leading: Image.asset(inc ? 'assets/icons/income.png' : 'assets/icons/debts.png', width: 40, height: 40),
          title: Text('${m['note'] ?? ''}'),
          subtitle: Text('${m['date']}'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('${inc ? '+' : '-'}${fmt(m['amount'])}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: inc ? kGreen : kRed)),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: kRed),
              onPressed: () async {
                if (await confirm(c, 'حذف هذا القيد؟')) {
                  await DB.db.delete('cash', where: 'id=?', whereArgs: [m['id']]);
                  r();
                }
              },
            ),
          ]),
        );
      },
    );

Future<void> _cashForm(BuildContext c, String type, VoidCallback r) => showForm(
      c,
      type == 'income' ? 'إيراد جديد' : 'مصروف جديد',
      [const F('amt', 'المبلغ', num: true), const F('note', 'البيان')],
      (v) async {
        final a = parseNum(v['amt']!);
        if (a <= 0) throw Exception('أدخل مبلغاً صحيحاً');
        await DB.db.insert('cash', {'type': type, 'amount': a, 'note': v['note'], 'date': nowStr()});
        r();
      },
    );
