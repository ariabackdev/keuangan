import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(MaterialApp(
      title: 'Keuangan',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal),
      home: const Home(),
    ));

/// amount > 0 = pemasukan, < 0 = pengeluaran. Rupiah bulat, tanpa desimal.
class Tx {
  final int amount;
  final String note;
  final DateTime date;
  Tx(this.amount, this.note, this.date);

  Map<String, dynamic> toJson() => {'a': amount, 'n': note, 'd': date.toIso8601String()};
  factory Tx.fromJson(Map<String, dynamic> j) => Tx(j['a'], j['n'], DateTime.parse(j['d']));
}

String rp(int v) {
  final s = v.abs().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');
  return '${v < 0 ? '-' : ''}Rp $s';
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<Tx> txs = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  // ponytail: semua transaksi disimpan sebagai satu JSON di shared_preferences.
  // Cukup untuk ribuan entri; ganti ke sqflite/drift kalau butuh query/filter berat.
  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString('txs');
    if (raw != null) {
      setState(() => txs = (jsonDecode(raw) as List).map((e) => Tx.fromJson(e)).toList());
    }
  }

  Future<void> _save() async =>
      (await SharedPreferences.getInstance()).setString('txs', jsonEncode(txs));

  Future<void> _add() async {
    final amount = TextEditingController(), note = TextEditingController();
    var expense = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Transaksi baru'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Keluar')),
                ButtonSegment(value: false, label: Text('Masuk')),
              ],
              selected: {expense},
              onSelectionChanged: (s) => set(() => expense = s.first),
            ),
            TextField(
              controller: amount,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(15),
              ],
              decoration: const InputDecoration(labelText: 'Jumlah (Rp)'),
            ),
            TextField(controller: note, decoration: const InputDecoration(labelText: 'Catatan')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    final v = int.tryParse(amount.text) ?? 0;
    if (ok != true || v <= 0) return;
    setState(() => txs.insert(0, Tx(expense ? -v : v, note.text.trim(), DateTime.now())));
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final inc = txs.where((t) => t.amount > 0).fold<int>(0, (s, t) => s + t.amount);
    final exp = txs.where((t) => t.amount < 0).fold<int>(0, (s, t) => s + t.amount);
    return Scaffold(
      appBar: AppBar(title: const Text('Catatan Keuangan')),
      floatingActionButton: FloatingActionButton(
        onPressed: _add,
        tooltip: 'Tambah transaksi',
        child: const Icon(Icons.add),
      ),
      body: Column(children: [
        Card(
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              const Text('Saldo'),
              Text(rp(inc + exp), style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                Text('Masuk ${rp(inc)}', style: const TextStyle(color: Colors.green)),
                Text('Keluar ${rp(-exp)}', style: const TextStyle(color: Colors.red)),
              ]),
            ]),
          ),
        ),
        Expanded(
          child: txs.isEmpty
              ? const Center(child: Text('Belum ada transaksi'))
              : ListView.builder(
                  itemCount: txs.length,
                  itemBuilder: (_, i) {
                    final t = txs[i], d = t.date;
                    return Dismissible(
                      key: ObjectKey(t),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: Colors.red,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 16),
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      onDismissed: (_) {
                        setState(() => txs.removeAt(i));
                        _save();
                        ScaffoldMessenger.of(context)
                          ..clearSnackBars()
                          ..showSnackBar(SnackBar(
                            content: const Text('Transaksi dihapus'),
                            action: SnackBarAction(
                              label: 'Urungkan',
                              onPressed: () {
                                setState(() => txs.insert(i, t));
                                _save();
                              },
                            ),
                          ));
                      },
                      child: ListTile(
                        leading: Icon(
                          t.amount > 0 ? Icons.south_west : Icons.north_east,
                          color: t.amount > 0 ? Colors.green : Colors.red,
                        ),
                        title: Text(t.note.isEmpty ? '-' : t.note),
                        subtitle: Text('${d.day}/${d.month}/${d.year}'),
                        trailing: Text(rp(t.amount)),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
