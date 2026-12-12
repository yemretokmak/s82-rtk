import 'package:flutter_test/flutter_test.dart';
import 'package:s82_rtk/receiver.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('eski ayarlar S82 profiline tasinir, X91 hazir gelir', () async {
    SharedPreferences.setMockInitialValues({'pco': '0.0900', 'lastMode': 'spp', 'lastId': 'AA:BB', 'lastName': 'S82-1234'});
    final p = await SharedPreferences.getInstance();
    Receivers.init(p);
    expect(Receivers.all.map((e) => e.name).toList(), ['South S82', 'CHC X91']);
    expect(Receivers.cur.name, 'South S82');
    expect(Receivers.cur.pco, closeTo(0.09, 1e-9));
    expect(Receivers.cur.devId, 'AA:BB');
    final x91 = Receivers.all[1];
    expect(x91.pco, closeTo(0.0910, 1e-9));
    Receivers.select(x91);
    Receivers.rememberDevice('spp', 'CC:DD', 'X91');
    // yeniden açılış: seçim ve cihazlar korunur
    Receivers.init(p);
    expect(Receivers.cur.id, 'x91');
    expect(Receivers.cur.devId, 'CC:DD');
    expect(Receivers.all.first.devId, 'AA:BB');
    final r = Receivers.add('Tersus BX306', 0.05);
    expect(Receivers.remove(r), true);
    expect(Receivers.remove(Receivers.all[1]), true); // aktif X91 silinir -> S82 seçilir
    expect(Receivers.cur.id, 's82');
    expect(Receivers.remove(Receivers.cur), false); // son alıcı silinmez
  });
}
