import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:s82_rtk/gnss.dart';
import 'package:s82_rtk/project.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakePath extends PathProviderPlatform with MockPlatformInterfaceMixin {
  final String dir;
  FakePath(this.dir);
  @override
  Future<String?> getApplicationDocumentsPath() async => dir;
  @override
  Future<String?> getTemporaryPath() async => dir;
}

void main() {
  test('eski veriler Varsayilan projeye tasinir, projeler arasi gecis', () async {
    final tmp = await Directory.systemTemp.createTemp('s82');
    PathProviderPlatform.instance = FakePath(tmp.path);
    SharedPreferences.setMockInitialValues({
      'measured': 'N1 530000.000 4100000.000 10.000 FIX',
      'stake': 'P1 530001.000 4100001.000 0.000\nP2 530002.000 4100002.000 0.000',
      'cm': '27',
    });
    final prefs = await SharedPreferences.getInstance();
    await Projects.init(prefs);
    expect(Projects.all.length, 1);
    expect(Projects.cur.name, 'Varsayılan');
    expect(Projects.get('measured').length, 1);
    expect(Projects.get('stake').length, 2);

    final b = await Projects.create('Ada 249');
    expect(Projects.cur.id, b.id);
    expect(Projects.get('stake'), isEmpty);
    Projects.put('measured', [Pt('X1', 1, 2, 3)]);
    await Future.delayed(const Duration(milliseconds: 50));

    final a = Projects.all.firstWhere((p) => p.name == 'Varsayılan');
    await Projects.activate(a.id);
    expect(Projects.get('stake').length, 2);
    expect(Projects.counts(b), (1, 0));

    // yeniden açılışta aktif proje hatırlanır
    await Projects.init(prefs);
    expect(Projects.cur.id, a.id);
    expect(Projects.all.length, 2);

    expect(await Projects.delete(a), true);
    expect(Projects.cur.id, b.id);
    expect(Projects.get('measured').first.name, 'X1');
    expect(await Projects.delete(b), false); // son proje silinmez
    await tmp.delete(recursive: true);
  });
}
