import 'package:flutter/material.dart';
import 'db.dart';
import 'pages.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DB.init();
  runApp(const StocklyApp());
}

class StocklyApp extends StatelessWidget {
  const StocklyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tavrynexo Stockly',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: kInk, primary: kInk, secondary: kAmber),
        scaffoldBackgroundColor: kBg,
        fontFamily: 'Segoe UI',
      ),
      builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const Home(),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int i = 0;

  static const items = <(String, String)>[
    ('لوحة التحكم', 'dashboard'),
    ('المنتجات', 'products'),
    ('المخازن', 'warehouse'),
    ('حركة المخزون', 'movements'),
    ('العملاء والموردون', 'partners'),
    ('الديون', 'debts'),
    ('الصندوق', 'cash'),
  ];

  Widget page(int k) {
    switch (k) {
      case 0:
        return const DashboardPage();
      case 1:
        return productsPage();
      case 2:
        return warehousesPage();
      case 3:
        return movementsPage();
      case 4:
        return partnersPage();
      case 5:
        return debtsPage();
      default:
        return cashPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(children: [
        Container(
          width: 230,
          color: kInk,
          child: Column(children: [
            const SizedBox(height: 24),
            Image.asset('assets/icons/logo.png', width: 72, height: 72),
            const SizedBox(height: 8),
            const Text('Tavrynexo', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 1)),
            const Text('Stockly', style: TextStyle(color: kAmber, fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: 4)),
            const SizedBox(height: 24),
            for (var k = 0; k < items.length; k++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                child: ListTile(
                  selected: i == k,
                  selectedTileColor: Colors.white12,
                  selectedColor: kAmber,
                  iconColor: Colors.white70,
                  textColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  leading: Image.asset('assets/icons/${items[k].$2}.png', width: 30, height: 30),
                  title: Text(items[k].$1),
                  onTap: () => setState(() => i = k),
                ),
              ),
          ]),
        ),
        Expanded(child: KeyedSubtree(key: ValueKey('p$i-${DateTime.now().millisecondsSinceEpoch}'), child: page(i))),
      ]),
    );
  }
}
