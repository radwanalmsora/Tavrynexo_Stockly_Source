import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

typedef Rec = Map<String, Object?>;

double n(Object? v) => (v as num?)?.toDouble() ?? 0;
String fmt(Object? v) => NumberFormat('#,##0.##').format(n(v));
double parseNum(String s) => double.tryParse(s.trim().replaceAll(',', '.')) ?? 0;
String nowStr() => DateTime.now().toIso8601String().substring(0, 16).replaceAll('T', ' ');

class DB {
  static late Database db;
  static late String path;

  static const _schema = [
    'CREATE TABLE warehouses(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, location TEXT)',
    'CREATE TABLE products(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, sku TEXT, unit TEXT, cost REAL DEFAULT 0, price REAL DEFAULT 0, min_qty REAL DEFAULT 0)',
    'CREATE TABLE stock(product_id INTEGER, warehouse_id INTEGER, qty REAL DEFAULT 0, PRIMARY KEY(product_id, warehouse_id))',
    'CREATE TABLE partners(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, phone TEXT, type TEXT NOT NULL)',
    'CREATE TABLE movements(id INTEGER PRIMARY KEY AUTOINCREMENT, product_id INTEGER, warehouse_id INTEGER, type TEXT, qty REAL, price REAL DEFAULT 0, partner_id INTEGER, date TEXT, note TEXT)',
    'CREATE TABLE debts(id INTEGER PRIMARY KEY AUTOINCREMENT, partner_id INTEGER, kind TEXT, amount REAL, paid REAL DEFAULT 0, date TEXT, note TEXT)',
    'CREATE TABLE cash(id INTEGER PRIMARY KEY AUTOINCREMENT, type TEXT, amount REAL, note TEXT, date TEXT)',
  ];

  static Future<void> init() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await getApplicationSupportDirectory();
    path = p.join(dir.path, 'stockly.db');
    db = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (d, v) async {
          for (final s in _schema) {
            await d.execute(s);
          }
          await d.insert('warehouses', {'name': 'المخزن الرئيسي', 'location': ''});
        },
      ),
    );
  }

  static Future<List<Rec>> q(String sql, [List<Object?>? a]) => db.rawQuery(sql, a);

  static Future<double> sum(String sql, [List<Object?>? a]) async {
    final r = await db.rawQuery(sql, a);
    return r.isEmpty ? 0 : n(r.first.values.first);
  }

  /// حركة مخزون: type = in (استلام) أو out (صرف)
  static Future<void> move({
    required int pid,
    required int wid,
    required String type,
    required double qty,
    double price = 0,
    int? partner,
    double paid = 0,
    String note = '',
  }) async {
    if (qty <= 0) throw Exception('أدخل كمية صحيحة');
    await db.transaction((t) async {
      final sign = type == 'in' ? 1 : -1;
      final cur = await t.rawQuery('SELECT qty FROM stock WHERE product_id=? AND warehouse_id=?', [pid, wid]);
      final have = cur.isEmpty ? 0.0 : n(cur.first['qty']);
      if (sign < 0 && have < qty) throw Exception('الكمية المتاحة في هذا المخزن: ${fmt(have)}');
      await t.insert('stock', {'product_id': pid, 'warehouse_id': wid, 'qty': have + sign * qty},
          conflictAlgorithm: ConflictAlgorithm.replace);
      await t.insert('movements', {
        'product_id': pid, 'warehouse_id': wid, 'type': type, 'qty': qty,
        'price': price, 'partner_id': partner, 'date': nowStr(), 'note': note,
      });
      final total = qty * price;
      if (paid > 0) {
        await t.insert('cash', {
          'type': type == 'out' ? 'income' : 'expense',
          'amount': paid > total ? total : paid,
          'note': type == 'out' ? 'دفعة بيع' : 'دفعة شراء',
          'date': nowStr(),
        });
      }
      if (partner != null && total - paid > 0.001) {
        await t.insert('debts', {
          'partner_id': partner,
          'kind': type == 'out' ? 'receivable' : 'payable',
          'amount': total - paid,
          'paid': 0,
          'date': nowStr(),
          'note': type == 'out' ? 'باقي فاتورة صرف' : 'باقي فاتورة استلام',
        });
      }
    });
  }

  static Future<void> transfer({required int pid, required int from, required int to, required double qty, String note = ''}) async {
    if (from == to) throw Exception('اختر مخزنين مختلفين');
    if (qty <= 0) throw Exception('أدخل كمية صحيحة');
    await db.transaction((t) async {
      final cur = await t.rawQuery('SELECT qty FROM stock WHERE product_id=? AND warehouse_id=?', [pid, from]);
      final have = cur.isEmpty ? 0.0 : n(cur.first['qty']);
      if (have < qty) throw Exception('الكمية المتاحة في المخزن المصدر: ${fmt(have)}');
      await t.insert('stock', {'product_id': pid, 'warehouse_id': from, 'qty': have - qty},
          conflictAlgorithm: ConflictAlgorithm.replace);
      final c2 = await t.rawQuery('SELECT qty FROM stock WHERE product_id=? AND warehouse_id=?', [pid, to]);
      final h2 = c2.isEmpty ? 0.0 : n(c2.first['qty']);
      await t.insert('stock', {'product_id': pid, 'warehouse_id': to, 'qty': h2 + qty},
          conflictAlgorithm: ConflictAlgorithm.replace);
      final d = nowStr();
      await t.insert('movements', {'product_id': pid, 'warehouse_id': from, 'type': 'transfer_out', 'qty': qty, 'date': d, 'note': note});
      await t.insert('movements', {'product_id': pid, 'warehouse_id': to, 'type': 'transfer_in', 'qty': qty, 'date': d, 'note': note});
    });
  }
}
