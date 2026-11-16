import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:s82_rtk/gnss.dart';
import 'package:s82_rtk/main.dart';
import 'package:s82_rtk/project.dart';
import 'package:s82_rtk/stake_line.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakePath extends PathProviderPlatform with MockPlatformInterfaceMixin {
  final String dir;
  FakePath(this.dir);
  @override
  Future<String?> getApplicationDocumentsPath() async => dir;
}

void main() {
  testWidgets('hat aplikasyonu ekrani: sag/sol ve istasyon', (t) async {
    final tmp = Directory.systemTemp.createTempSync('s82w');
    PathProviderPlatform.instance = FakePath(tmp.path);
    SharedPreferences.setMockInitialValues({'cm': '27'});
    await t.runAsync(() async {
      prefs = await SharedPreferences.getInstance();
      await Projects.init(prefs);
    });
    // Hat: kuzeye 10 m; konum: hattın 0.25 m doğusu, A'dan 4 m
    final a = Pt('A', 530000, 4100000, 0), b = Pt('B', 530000, 4100010, 0);
    stakeLine = StakeLine(a, b);
    stakeMode = 'hat';
    final ll = Tm.inverse(530000.25, 4100004, 27);
    Gnss.lat = ll[0]; Gnss.lon = ll[1]; Gnss.fix = 4;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: StakePage())));
    await t.pump();
    expect(find.textContaining('SOLA 0.250'), findsOneWidget);
    expect(find.textContaining("A'dan 4.000"), findsOneWidget);
    tmp.deleteSync(recursive: true);
  });
}
