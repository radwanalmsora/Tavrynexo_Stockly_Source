import 'package:flutter/material.dart';
import 'db.dart';

const kInk = Color(0xFF0E3B43);
const kAmber = Color(0xFFF2A541);
const kBg = Color(0xFFF4F7F7);
const kRed = Color(0xFFC0392B);
const kGreen = Color(0xFF1E8449);

class F {
  final String k, l, init;
  final bool num;
  final Map<String, String>? opts;
  const F(this.k, this.l, {this.num = false, this.init = '', this.opts});
}

Future<void> showForm(BuildContext c, String title, List<F> fs, Future<void> Function(Map<String, String>) onSave) async {
  final ctrls = {for (final f in fs) f.k: TextEditingController(text: f.init)};
  final sel = {
    for (final f in fs.where((f) => f.opts != null))
      f.k: (f.opts!.containsKey(f.init) ? f.init : (f.opts!.keys.isEmpty ? '' : f.opts!.keys.first))
  };
  String? err;
  await showDialog(
    context: c,
    builder: (_) => StatefulBuilder(builder: (ctx, set) {
      return AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (err != null)
                Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(err!, style: const TextStyle(color: kRed))),
              for (final f in fs)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: f.opts != null
                      ? DropdownButtonFormField<String>(
                          value: sel[f.k],
                          isExpanded: true,
                          decoration: InputDecoration(labelText: f.l, border: const OutlineInputBorder()),
                          items: [for (final e in f.opts!.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                          onChanged: (v) => set(() => sel[f.k] = v ?? ''),
                        )
                      : TextField(
                          controller: ctrls[f.k],
                          keyboardType: f.num ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
                          decoration: InputDecoration(labelText: f.l, border: const OutlineInputBorder()),
                        ),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              final m = {for (final f in fs) f.k: f.opts != null ? (sel[f.k] ?? '') : ctrls[f.k]!.text.trim()};
              try {
                await onSave(m);
                if (ctx.mounted) Navigator.pop(ctx);
              } catch (e) {
                set(() => err = e.toString().replaceFirst('Exception: ', ''));
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      );
    }),
  );
}

Future<bool> confirm(BuildContext c, String msg) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: const Text('تأكيد'),
      content: Text(msg),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: kRed), onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
      ],
    ),
  );
  return r ?? false;
}

class ListPage extends StatefulWidget {
  final String title;
  final String icon;
  final Future<List<Rec>> Function() load;
  final Widget Function(BuildContext, Rec, VoidCallback) item;
  final List<Widget> Function(BuildContext, VoidCallback) actions;
  const ListPage({super.key, required this.title, required this.icon, required this.load, required this.item, required this.actions});
  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<ListPage> {
  late Future<List<Rec>> f = widget.load();
  void reload() => setState(() => f = widget.load());

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Image.asset('assets/icons/${widget.icon}.png', width: 44, height: 44),
          const SizedBox(width: 12),
          Text(widget.title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: kInk)),
          const Spacer(),
          for (final a in widget.actions(context, reload)) Padding(padding: const EdgeInsetsDirectional.only(start: 8), child: a),
        ]),
        const SizedBox(height: 16),
        Expanded(
          child: FutureBuilder<List<Rec>>(
            future: f,
            builder: (c, s) {
              if (s.hasError) return Center(child: Text('خطأ: ${s.error}'));
              if (!s.hasData) return const Center(child: CircularProgressIndicator());
              final rows = s.data!;
              if (rows.isEmpty) return const Center(child: Text('لا توجد بيانات بعد. ابدأ بالإضافة من الزر أعلاه.', style: TextStyle(color: Colors.black54)));
              return ListView.separated(
                itemCount: rows.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (c, i) => Card(margin: EdgeInsets.zero, elevation: 0, color: Colors.white, child: widget.item(c, rows[i], reload)),
              );
            },
          ),
        ),
      ]),
    );
  }
}
