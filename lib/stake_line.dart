import 'dart:math';

import 'gnss.dart';

/// Hat (kenar) aplikasyonu: A→B doğrusuna göre konum.
/// Koordinatlar TM: y = sağa (doğu), x = yukarı (kuzey).
class StakeLine {
  Pt a, b;
  String name;
  StakeLine(this.a, this.b, [this.name = '']);

  double get length {
    final de = b.y - a.y, dn = b.x - a.x;
    return sqrt(de * de + dn * dn);
  }

  /// Hat semti (A→B), derece, kuzeyden saat yönü
  double get azimuth => (atan2(b.y - a.y, b.x - a.x) * 180 / pi + 360) % 360;

  void reverse() {
    final t = a;
    a = b;
    b = t;
  }

  /// P noktasının hatta göre konumu
  LinePos at(double py, double px) {
    final de = b.y - a.y, dn = b.x - a.x;
    final l = sqrt(de * de + dn * dn);
    if (l < 1e-6) return LinePos(0, 0, l, a.y, a.x, a.z);
    final s = ((py - a.y) * de + (px - a.x) * dn) / l; // A'dan hat boyunca (istasyon)
    final o = ((py - a.y) * dn - (px - a.x) * de) / l; // + sağ, − sol (A→B yönüne bakınca)
    final fy = a.y + de * s / l, fx = a.x + dn * s / l; // dik ayak noktası
    // Hat üzerindeki kot: iki ucun kotu varsa doğrusal enterpolasyon
    final hasZ = a.z != 0 || b.z != 0;
    final fz = hasZ ? a.z + (b.z - a.z) * (s / l) : double.nan;
    return LinePos(s, o, l, fy, fx, fz);
  }

  /// İstasyon s (A'dan, m) ve ofset o (+ sağ) -> nokta
  Pt pointAt(double s, double o, String name) {
    final l = length;
    final de = (b.y - a.y) / l, dn = (b.x - a.x) / l;
    final y = a.y + de * s + dn * o;
    final x = a.x + dn * s - de * o;
    final hasZ = a.z != 0 || b.z != 0;
    final z = hasZ ? a.z + (b.z - a.z) * (s / l) : 0.0;
    return Pt(name, y, x, z);
  }

  /// Hattı eşit aralıklarla böl (uçlar dahil)
  List<Pt> divide(double step, String prefix) {
    final l = length;
    if (step <= 0 || l <= 0) return [];
    final out = <Pt>[];
    var i = 0;
    for (double s = 0; s < l - 1e-6; s += step) {
      out.add(pointAt(s, 0, '$prefix${(++i)}'));
    }
    out.add(pointAt(l, 0, '$prefix${++i}'));
    return out;
  }
}

class LinePos {
  final double s, o, length, footY, footX, footZ;
  LinePos(this.s, this.o, this.length, this.footY, this.footX, this.footZ);
  bool get before => s < 0;
  bool get after => s > length;
}

/// En yakın kenarı bul (çizgi listesi: her biri [y, x, z] noktaları)
(Pt, Pt, double)? nearestSegment(List<List<List<double>>> lines, double py, double px) {
  (Pt, Pt, double)? best;
  for (final l in lines) {
    for (var i = 0; i + 1 < l.length; i++) {
      final p1 = l[i], p2 = l[i + 1];
      final de = p2[0] - p1[0], dn = p2[1] - p1[1];
      final len2 = de * de + dn * dn;
      if (len2 < 1e-8) continue;
      final t = (((py - p1[0]) * de + (px - p1[1]) * dn) / len2).clamp(0.0, 1.0);
      final cy = p1[0] + de * t, cx = p1[1] + dn * t;
      final d = sqrt((py - cy) * (py - cy) + (px - cx) * (px - cx));
      if (best == null || d < best.$3) {
        best = (Pt('K${i + 1}', p1[0], p1[1], p1[2]), Pt('K${i + 2}', p2[0], p2[1], p2[2]), d);
      }
    }
  }
  return best;
}

/// Aplikasyon ekranının modu ve seçili hat (uygulama genelinde)
String stakeMode = 'nokta'; // 'nokta' | 'hat'
StakeLine? stakeLine;
