import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/main.dart';

void main() {
  test('format rupiah & JSON roundtrip', () {
    expect(rp(1500000), 'Rp 1.500.000');
    expect(rp(-500), '-Rp 500');
    expect(rp(0), 'Rp 0');
    final t = Tx(-2000, 'kopi', DateTime(2026, 12, 19));
    final b = Tx.fromJson(t.toJson());
    expect([b.amount, b.note, b.date], [t.amount, t.note, t.date]);
  });
}
