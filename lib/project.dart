import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'gnss.dart';
import 'ncz.dart';

/// Bir iş/proje: kendi ölçülen noktaları, aplikasyon listesi, NCZ çizimi ve orta meridyeni.
/// Diskte: `belgeler/projeler/ID/` altında meta.json, olcum.ncn, apl.ncn, cizim.ncz
class Project {
  final String id;
  String name;
  DateTime created;
  DateTime used;
  String drawingName;
  String cm; // '0' = otomatik
  Project(this.id, this.name, this.created, this.used, {this.drawingName = '', this.cm = '0'});

  Map<String, dynamic> toJson() => {
        'name': name,
        'created': created.toIso8601String(),
        'used': used.toIso8601String(),
        'drawingName': drawingName,
        'cm': cm,
      };

  static Project fromJson(String id, Map<String, dynamic> j) => Project(
        id,
        j['name'] ?? id,
        DateTime.tryParse(j['created'] ?? '') ?? DateTime.now(),
        DateTime.tryParse(j['used'] ?? '') ?? DateTime.now(),
        drawingName: j['drawingName'] ?? '',
        cm: j['cm'] ?? '0',
      );
}

class Projects {
  static late Directory root;
  static late SharedPreferences _prefs;
  static final List<Project> all = [];
  static late Project cur;
  static final Map<String, List<Pt>> _cache = {'measured': [], 'stake': []};
  static NczDrawing? drawing;

  static const _files = {'measured': 'olcum.ncn', 'stake': 'apl.ncn'};

  static Directory dir(Project p) => Directory('${root.path}/${p.id}');
  static File file(Project p, String name) => File('${root.path}/${p.id}/$name');
  static File get drawingFile => file(cur, 'cizim.ncz');

  static Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
    root = Directory('${(await getApplicationDocumentsDirectory()).path}/projeler');
    await root.create(recursive: true);
    await _loadList();
    if (all.isEmpty) await _migrateLegacy();
    final active = prefs.getString('activeProject');
    final p = all.firstWhere((e) => e.id == active, orElse: () => all.first);
    await activate(p.id);
  }

  static Future<void> _loadList() async {
    all.clear();
    await for (final d in root.list()) {
      if (d is! Directory) continue;
      final id = d.path.split(Platform.pathSeparator).last;
      final m = File('${d.path}/meta.json');
      try {
        all.add(Project.fromJson(id, jsonDecode(await m.readAsString()) as Map<String, dynamic>));
      } catch (_) {
        all.add(Project(id, id, DateTime.now(), DateTime.now()));
      }
    }
    all.sort((a, b) => b.used.compareTo(a.used));
  }

  /// v0.4 ve öncesi: noktalar ayarlarda, çizim belgelerde duruyordu -> "Varsayılan" projeye taşı
  static Future<void> _migrateLegacy() async {
    final p = await create('Varsayılan', activateNow: false);
    final m = _prefs.getString('measured') ?? '';
    final s = _prefs.getString('stake') ?? '';
    if (m.isNotEmpty) await file(p, 'olcum.ncn').writeAsString(m);
    if (s.isNotEmpty) await file(p, 'apl.ncn').writeAsString(s);
    final old = File('${root.parent.path}/cizim.ncz');
    if (await old.exists()) {
      await old.copy(file(p, 'cizim.ncz').path);
      p.drawingName = _prefs.getString('drawingName') ?? 'cizim.ncz';
    }
    p.cm = _prefs.getString('cm') ?? '0';
    await _saveMeta(p);
  }

  static String _newId() => DateTime.now().millisecondsSinceEpoch.toString();

  static Future<void> _saveMeta(Project p) =>
      file(p, 'meta.json').writeAsString(jsonEncode(p.toJson()));

  static Future<Project> create(String name, {bool activateNow = true}) async {
    final now = DateTime.now();
    final p = Project(_newId(), name.trim().isEmpty ? 'Proje' : name.trim(), now, now);
    await dir(p).create(recursive: true);
    await _saveMeta(p);
    all.insert(0, p);
    if (activateNow) await activate(p.id);
    return p;
  }

  static Future<void> activate(String id) async {
    final p = all.firstWhere((e) => e.id == id);
    cur = p;
    p.used = DateTime.now();
    await _saveMeta(p);
    for (final k in _files.keys) {
      final f = file(p, _files[k]!);
      _cache[k] = (await f.exists()) ? Pt.parseText(await f.readAsString()) : [];
    }
    drawing = null;
    final df = drawingFile;
    if (await df.exists()) {
      try { drawing = Ncz.parse(await df.readAsBytes()); } catch (_) {}
    }
    await _prefs.setString('activeProject', p.id);
    await _prefs.setString('cm', p.cm);
    all.sort((a, b) => b.used.compareTo(a.used));
  }

  static Future<void> rename(Project p, String name) async {
    if (name.trim().isEmpty) return;
    p.name = name.trim();
    await _saveMeta(p);
  }

  /// Aktif proje silinirse en son kullanılan diğer proje açılır; son proje silinemez.
  static Future<bool> delete(Project p) async {
    if (all.length <= 1) return false;
    all.removeWhere((e) => e.id == p.id);
    await dir(p).delete(recursive: true);
    if (p.id == cur.id) await activate(all.first.id);
    return true;
  }

  static List<Pt> get(String key) => List.of(_cache[key] ?? const []);

  static void put(String key, List<Pt> l) {
    _cache[key] = List.of(l);
    file(cur, _files[key]!).writeAsString(l.map((p) => p.fmt()).join('\n'));
  }

  static Future<void> setDrawing(String name, List<int> bytes, NczDrawing d) async {
    drawing = d;
    cur.drawingName = name;
    await drawingFile.writeAsBytes(bytes);
    await _saveMeta(cur);
  }

  static Future<void> setCm(String cm) async {
    cur.cm = cm;
    await _saveMeta(cur);
  }

  /// Liste ekranı için nokta sayıları (aktif proje bellekten, diğerleri dosyadan)
  static (int, int) counts(Project p) {
    if (p.id == cur.id) return (_cache['measured']!.length, _cache['stake']!.length);
    int n(String f) {
      final x = file(p, f);
      if (!x.existsSync()) return 0;
      return x.readAsLinesSync().where((l) => l.trim().isNotEmpty).length;
    }
    return (n('olcum.ncn'), n('apl.ncn'));
  }

  /// Projeyi tek metin olarak dışa aktar (paylaşma için)
  static String exportText(Project p) {
    String read(String f) {
      final x = file(p, f);
      return x.existsSync() ? x.readAsStringSync().trim() : '';
    }
    return '# Proje: ${p.name}\n# Ölçülen noktalar (ad Y X Z)\n${read('olcum.ncn')}\n\n'
        '# Aplikasyon noktaları\n${read('apl.ncn')}\n';
  }
}
