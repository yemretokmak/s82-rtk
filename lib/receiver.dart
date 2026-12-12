import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Alıcı profili: hangi GNSS alıcısı kullanılıyor, anten faz merkezi ofseti ve
/// en son bağlanılan Bluetooth cihazı.
class Receiver {
  String id;
  String name;
  double pco; // anten altı (ARP) -> L1 faz merkezi, m
  String devMode; // 'spp' | 'ble' | ''
  String devId;
  String devName;
  Receiver(this.id, this.name, this.pco, {this.devMode = '', this.devId = '', this.devName = ''});

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'pco': pco, 'devMode': devMode, 'devId': devId, 'devName': devName};

  static Receiver fromJson(Map<String, dynamic> j) => Receiver(
        j['id'] ?? '',
        j['name'] ?? '?',
        (j['pco'] as num?)?.toDouble() ?? 0,
        devMode: j['devMode'] ?? '',
        devId: j['devId'] ?? '',
        devName: j['devName'] ?? '',
      );
}

class Receivers {
  static late SharedPreferences _p;
  static final List<Receiver> all = [];
  static late Receiver cur;

  /// Bilinen alıcılar. S82: etiket "L1 = 88,4 mm"; X91: CHC kumanda yazılımı anten tablosu "Alt" = 0,0910 m
  /// (IGS CHCX91+S kalibrasyonu L1 U = 80,68 mm; CHC'nin kendi değeri esas alındı).
  static List<Receiver> defaults() => [
        Receiver('s82', 'South S82', 0.0884),
        Receiver('x91', 'CHC X91', 0.0910),
      ];

  static void init(SharedPreferences prefs) {
    _p = prefs;
    all.clear();
    final raw = prefs.getString('receivers');
    if (raw != null) {
      try {
        all.addAll((jsonDecode(raw) as List).map((e) => Receiver.fromJson(e as Map<String, dynamic>)));
      } catch (_) {}
    }
    if (all.isEmpty) {
      // v0.7 ve öncesi: tek alıcı (S82) ayarları -> S82 profiline taşı
      all.addAll(defaults());
      final s82 = all.first;
      s82.pco = double.tryParse((prefs.getString('pco') ?? '').replaceAll(',', '.')) ?? s82.pco;
      s82.devMode = prefs.getString('lastMode') ?? '';
      s82.devId = prefs.getString('lastId') ?? '';
      s82.devName = prefs.getString('lastName') ?? '';
      _save();
    }
    final active = prefs.getString('rxActive');
    cur = all.firstWhere((r) => r.id == active, orElse: () => all.first);
  }

  static void _save() => _p.setString('receivers', jsonEncode(all.map((e) => e.toJson()).toList()));

  static void select(Receiver r) {
    cur = r;
    _p.setString('rxActive', r.id);
  }

  static void update() => _save();

  static Receiver add(String name, double pco) {
    final r = Receiver('rx${DateTime.now().millisecondsSinceEpoch}', name.trim().isEmpty ? 'Alıcı' : name.trim(), pco);
    all.add(r);
    _save();
    return r;
  }

  /// Son profil silinemez; aktif silinirse ilk profil seçilir.
  static bool remove(Receiver r) {
    if (all.length <= 1) return false;
    all.removeWhere((e) => e.id == r.id);
    if (cur.id == r.id) select(all.first);
    _save();
    return true;
  }

  /// Bağlanılan cihazı aktif profile kaydet
  static void rememberDevice(String mode, String id, String name) {
    cur.devMode = mode;
    cur.devId = id;
    cur.devName = name;
    _save();
  }
}
