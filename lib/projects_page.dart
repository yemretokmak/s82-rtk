import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'main.dart';
import 'project.dart';

/// Proje listesi: aç, yeni oluştur, yeniden adlandır, paylaş, sil
class ProjectsPage extends StatefulWidget {
  const ProjectsPage({super.key});
  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  Future<String?> askName(String title, [String initial = '']) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
        context: context,
        builder: (d) => AlertDialog(
              title: Text(title),
              content: TextField(
                  controller: c,
                  autofocus: true,
                  decoration: const InputDecoration(hintText: 'ör. Bodrum Ada 249 Parsel 1'),
                  onSubmitted: (v) => Navigator.pop(d, v)),
              actions: [
                TextButton(onPressed: () => Navigator.pop(d), child: const Text('Vazgeç')),
                TextButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('Tamam')),
              ],
            ));
  }

  Future<void> open(Project p) async {
    if (p.id != Projects.cur.id) {
      await Projects.activate(p.id);
      target = null;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> newProject() async {
    final n = await askName('Yeni proje');
    if (n == null || n.trim().isEmpty) return;
    await Projects.create(n);
    target = null;
    if (mounted) Navigator.pop(context);
  }

  Future<void> remove(Project p) async {
    final (m, s) = Projects.counts(p);
    final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
              title: Text('"${p.name}" silinsin mi?'),
              content: Text('$m ölçülen nokta, $s aplikasyon noktası'
                  '${p.drawingName.isNotEmpty ? ' ve ${p.drawingName}' : ''} kalıcı olarak silinecek.\n\n'
                  'Önce "Paylaş" ile yedek almanı öneririm.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
                TextButton(
                    onPressed: () => Navigator.pop(d, true),
                    child: const Text('Sil', style: TextStyle(color: red))),
              ],
            ));
    if (ok != true) return;
    final wasCur = p.id == Projects.cur.id;
    if (!await Projects.delete(p)) {
      if (mounted) toast(context, 'Son proje silinemez');
      return;
    }
    if (wasCur) target = null;
    setState(() {});
  }

  String date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Projeler')),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: newProject, icon: const Icon(Icons.add), label: const Text('Yeni proje')),
      body: ListView(padding: const EdgeInsets.only(bottom: 90), children: [
        for (final p in Projects.all)
          Builder(builder: (_) {
            final (m, s) = Projects.counts(p);
            final active = p.id == Projects.cur.id;
            return ListTile(
              leading: Icon(active ? Icons.folder_open : Icons.folder, color: active ? acc : dim),
              title: Text(p.name, style: TextStyle(fontWeight: active ? FontWeight.bold : FontWeight.normal)),
              subtitle: Text('$m ölçülen · $s aplikasyon'
                  '${p.drawingName.isNotEmpty ? ' · ${p.drawingName}' : ''}\n'
                  'Son kullanım ${date(p.used)}${active ? ' · AÇIK' : ''}'),
              isThreeLine: true,
              onTap: () => open(p),
              trailing: PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'ad') {
                    final n = await askName('Yeniden adlandır', p.name);
                    if (n != null) { await Projects.rename(p, n); setState(() {}); }
                  } else if (v == 'paylas') {
                    SharePlus.instance.share(ShareParams(text: Projects.exportText(p), subject: '${p.name}.ncn'));
                  } else if (v == 'sil') {
                    remove(p);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'ad', child: Text('Yeniden adlandır')),
                  PopupMenuItem(value: 'paylas', child: Text('Paylaş (noktalar)')),
                  PopupMenuItem(value: 'sil', child: Text('Sil')),
                ],
              ),
            );
          }),
      ]),
    );
  }
}
