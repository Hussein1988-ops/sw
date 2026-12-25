import 'package:flutter/material.dart';
import 'anim.dart';
import 'main.dart';
import 'tools.dart';

// مراحل الأرشفة الإلكترونية
const stages = ['لم يُستلم', 'تم الاستلام', 'تمت الأرشفة', 'سُلّم للأرشيف الورقي'];
const stageColors = [Colors.grey, Colors.orange, Colors.blue, Colors.green];
const stageIcons = [Icons.hourglass_empty, Icons.move_to_inbox, Icons.cloud_done, Icons.inventory_2];
const arcKeys = ['arcStage', 'arcReceived', 'arcArchived', 'arcDelivered', 'arcKeeper'];

int stageOf(Map b) => (b['arcStage'] as int?) ?? 0;
Map<String, dynamic> arcOf(Map? b) => {for (final k in arcKeys) if (b?[k] != null) k: b![k]};

String? checkArc(Map arc, bool hasPhoto) {
  if (stageOf(arc) >= 2 && !hasPhoto) return 'أضف صورة الكتاب وهو مؤرشف';
  if (stageOf(arc) == 3 && '${arc['arcKeeper'] ?? ''}'.trim().isEmpty) return 'اكتب اسم موظف الأرشيف الورقي';
  return null;
}

Widget arcBadge(Map b) => Icon(stageIcons[stageOf(b)], color: stageColors[stageOf(b)]);

class ArchivePanel extends StatefulWidget {
  final Map<String, dynamic> data;
  const ArchivePanel({super.key, required this.data});
  @override
  State<ArchivePanel> createState() => _ArchivePanelState();
}

class _ArchivePanelState extends State<ArchivePanel> {
  static const stamp = ['arcReceived', 'arcArchived', 'arcDelivered'];

  void go(int n) => setState(() {
        widget.data['arcStage'] = n;
        for (var i = 0; i < 3; i++) {
          if (i < n) {
            widget.data[stamp[i]] ??= '$userName - ${fmt(DateTime.now())}';
          } else {
            widget.data.remove(stamp[i]);
          }
        }
      });

  @override
  Widget build(BuildContext context) {
    final s = stageOf(widget.data);
    return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
      const Text('الأرشفة الإلكترونية', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      for (var i = 1; i <= 3; i++)
        Pressable(child: ListTile(
            leading: AnimatedContainer(
                duration: const Duration(milliseconds: 400),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(shape: BoxShape.circle, color: i <= s ? stageColors[i] : Colors.grey.shade300),
                child: Icon(stageIcons[i], color: Colors.white)),
            title: Text(stages[i]),
            subtitle: Text('${widget.data[stamp[i - 1]] ?? 'اضغط للتأشير'}'),
            // الضغط على المرحلة الحالية يتراجع عنها
            onTap: () => go(s == i ? i - 1 : i))),
      if (s == 3)
        TextFormField(initialValue: '${widget.data['arcKeeper'] ?? ''}', decoration: const InputDecoration(labelText: 'اسم موظف الأرشيف الورقي'), onChanged: (v) => widget.data['arcKeeper'] = v),
    ])));
  }
}

class ArchivePage extends StatefulWidget {
  final List<Map<String, dynamic>> books;
  final void Function(Map<String, dynamic>) open;
  const ArchivePage({super.key, required this.books, required this.open});
  @override
  State<ArchivePage> createState() => _ArchivePageState();
}

class _ArchivePageState extends State<ArchivePage> {
  int stage = 0;
  @override
  Widget build(BuildContext context) {
    final total = widget.books.length;
    final done = widget.books.where((b) => stageOf(b) >= 2).length;
    final list = widget.books.where((b) => stageOf(b) == stage).toList().reversed.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('قسم الأرشفة الإلكترونية')),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(16), child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: total == 0 ? 0 : done / total),
            duration: const Duration(seconds: 1),
            builder: (_, v, __) => Column(children: [
                  SizedBox(width: 90, height: 90, child: CircularProgressIndicator(value: v, strokeWidth: 12, backgroundColor: Colors.black12)),
                  const SizedBox(height: 8),
                  Text('المؤرشف: $done من $total (${(v * 100).round()}%)'),
                ]))),
        Wrap(spacing: 6, children: [
          for (var i = 0; i < 4; i++)
            ChoiceChip(label: Text('${stages[i]} (${widget.books.where((b) => stageOf(b) == i).length})'), selected: stage == i, onSelected: (_) => setState(() => stage = i)),
        ]),
        Expanded(child: ListView(key: ValueKey(stage), children: [
          for (final (n, b) in list.indexed)
            Appear(index: n, child: Card(child: ListTile(
                leading: arcBadge(b),
                title: Text('${b['type']} ${b['no']} - ${b['subject']}'),
                subtitle: Text('${b['date']}${b['arcKeeper'] != null ? ' | ${b['arcKeeper']}' : ''}'),
                onTap: () {
                  Navigator.pop(context);
                  widget.open(b);
                }))),
        ])),
      ]),
    );
  }
}

class Greeting extends StatelessWidget {
  final String type;
  const Greeting({super.key, required this.type});
  @override
  Widget build(BuildContext context) {
    final h = DateTime.now().hour;
    return Appear(child: ListTile(
        leading: const FloatingLogo(size: 46),
        title: Text('${h < 12 ? 'صباح الخير' : 'مساء الخير'}، $userName', style: TextStyle(fontWeight: FontWeight.bold, color: typeColor(type))),
        subtitle: Text('اليوم ${fmt(DateTime.now())}')));
  }
}
