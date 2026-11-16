import 'package:flutter_test/flutter_test.dart';
import 'package:s82_rtk/gnss.dart';
import 'package:s82_rtk/stake_line.dart';

void main() {
  // Kuzeye giden 10 m'lik hat
  final l = StakeLine(Pt('A', 500000, 4100000, 10), Pt('B', 500000, 4100010, 20));
  test('istasyon ve ofset', () {
    final p = l.at(500000.3, 4100004); // hattın 0.3 m doğusu (sağı), A'dan 4 m
    expect(p.s, closeTo(4, 1e-9));
    expect(p.o, closeTo(0.3, 1e-9));
    expect(p.footZ, closeTo(14, 1e-9));
    expect(l.at(499999.5, 4100004).o, closeTo(-0.5, 1e-9)); // sol
    expect(l.at(500000, 4099998).before, true);
    expect(l.azimuth, closeTo(0, 1e-9));
  });
  test('egik hat, pointAt ters islem', () {
    final m = StakeLine(Pt('A', 530859.813, 4101899.275, 0), Pt('B', 530857.029, 4101905.373, 0));
    final q = m.pointAt(3.2, -0.75, 'Q');
    final r = m.at(q.y, q.x);
    expect(r.s, closeTo(3.2, 1e-6));
    expect(r.o, closeTo(-0.75, 1e-6));
  });
  test('bolme ve en yakin kenar', () {
    final d = l.divide(3, 'H');
    expect(d.map((e) => e.x - 4100000).toList(), [0, 3, 6, 9, 10]);
    final seg = nearestSegment([
      [[0, 0, 0], [10, 0, 0], [10, 10, 0]]
    ], 9.5, 6);
    expect(seg!.$1.y, 10);
    expect(seg.$3, closeTo(0.5, 1e-9));
  });
}
