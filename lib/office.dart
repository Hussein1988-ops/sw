import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'anim.dart';
import 'main.dart';
import 'push.dart';

// ===== الإدارة الخاصة بالواردة =====
const statuses = ['جديد', 'قيد الإجراء', 'منجز', 'محفوظ'];
const priorities = ['عادي', 'مهم', 'عاجل'];
const custodies = ['بذمة الواردة', 'أُحيل إلى السكرتارية', 'معروض على المدير', 'وقّعه المدير ووجّه به'];
const filters = ['الكل', 'بذمتي', 'بالسكرتارية', ...statuses, 'عاجل', 'متأخر'];

// تسميات خاصة بالوارد
String labelFor(String type, String key, String normal) => type != 'وارد' ? normal : const {
      'ref': 'عدد الكتاب', 'party': 'الدائرة أو الجهة الواردة منها', 'subject': 'موضوع الكتاب',
      'receiver': 'اسم من جلب البريد', 'sign': 'صورة اسم من جلب البريد', 'register': 'صورة التسجيل بسجل الوارد',
    }[key] ?? normal;

String today() => DateTime.now().toIso8601String().substring(0, 10);

bool matches(Map b, String f) {
  final s = b['status'] ?? 'جديد';
  if (f == 'الكل') return true;
  final custody = b['custody'] ?? custodies.first;
  if (f == 'بذمتي') return custody == custodies[0];
  if (f == 'بالسكرتارية') return custody == custodies[1];
  if (f == 'عاجل') return b['priority'] == 'عاجل';
  if (f == 'متأخر') {
    final due = '${b['due'] ?? ''}';
    return due.isNotEmpty && due.compareTo(today()) < 0 && s != 'منجز' && s != 'محفوظ';
  }
  return s == f;
}

class FilterBar extends StatelessWidget {
  final List<Map<String, dynamic>> books;
  final String selected;
  final ValueChanged<String> onSelect;
  const FilterBar({super.key, required this.books, required this.selected, required this.onSelect});
  @override
  Widget build(BuildContext context) => SizedBox(height: 52, child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      children: [
        for (final f in filters)
          Padding(padding: const EdgeInsets.all(4), child: Pressable(child: ChoiceChip(
              label: Text('$f (${books.where((b) => matches(b, f)).length})'),
              selected: f == selected,
              onSelected: (_) => onSelect(f)))),
      ]));
}

class WaridPanel extends StatefulWidget {
  final Map<String, dynamic> data;
  const WaridPanel({super.key, required this.data});
  @override
  State<WaridPanel> createState() => _WaridPanelState();
}

class _WaridPanelState extends State<WaridPanel> {
  Widget chips(String title, String key, List<String> items) => Column(children: [
        Text(title),
        Wrap(spacing: 6, children: [
          for (final v in items)
            ChoiceChip(label: Text(v), selected: (widget.data[key] ?? items.first) == v, onSelected: (_) => setState(() => widget.data[key] = v)),
        ]),
      ]);

  Widget field(String key, String label) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextFormField(initialValue: '${widget.data[key] ?? ''}', decoration: InputDecoration(labelText: label), onChanged: (v) => widget.data[key] = v));

  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
        const Text('إدارة الوارد', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        chips('نوع الوارد', 'kind', const ['كتاب رسمي من دائرة', 'طلب شخصي']),
        field('title', 'اسم الكتاب'),
        const SizedBox(height: 8),
        const Text('مسار الكتاب'),
        for (final c in custodies)
          Pressable(child: ListTile(
              dense: true,
              leading: Icon((widget.data['custody'] ?? custodies.first) == c ? Icons.radio_button_checked : Icons.radio_button_off),
              title: Text(c),
              onTap: () => setState(() {
                    if ((widget.data['custody'] ?? custodies.first) == c) return;
                    widget.data['custody'] = c;
                    widget.data['custodyLog'] = '${widget.data['custodyLog'] ?? ''}$c - $userName - ${today()}\n';
                  }))),
        if (widget.data['custodyLog'] != null) Text('${widget.data['custodyLog']}', style: const TextStyle(fontSize: 12, color: Colors.blueGrey)),
        field('directive', 'توجيه المدير (هامشه على الكتاب)'),
        chips('الحالة', 'status', statuses),
        chips('الأهمية', 'priority', priorities),
        field('to', 'محال إلى (القسم أو الموظف)'),
        field('action', 'الإجراء المتخذ / الهامش'),
        TextButton.icon(
            icon: const Icon(Icons.event),
            label: Text('آخر موعد للإجابة: ${widget.data['due'] ?? 'غير محدد'}'),
            onPressed: () async {
              final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100));
              if (d != null && mounted) setState(() => widget.data['due'] = d.toIso8601String().substring(0, 10));
            }),
      ])));
}

// ===== المراسلات =====
final msgs = FirebaseFirestore.instance.collection('messages');
Query<Map<String, dynamic>> boxQuery(String box) => msgs.where('box', isEqualTo: box);
File get seenFile => File('${dir.path}/seen_$uid.txt');

class MsgButton extends StatefulWidget {
  const MsgButton({super.key});
  @override
  State<MsgButton> createState() => _MsgButtonState();
}

class _MsgButtonState extends State<MsgButton> {
  final stream = (role == 'manager' ? msgs : boxQuery(role)).snapshots();
  @override
  Widget build(BuildContext context) => StreamBuilder(
      stream: stream,
      builder: (context, snap) {
        final seen = seenFile.existsSync() ? seenFile.readAsStringSync() : '';
        final n = (snap.data?.docs ?? []).where((d) => d.data()['from'] != uid && '${d.data()['at']}'.compareTo(seen) > 0).length;
        return IconButton(
            tooltip: 'المراسلات',
            icon: Badge(isLabelVisible: n > 0, label: Text('$n'), child: const Icon(Icons.forum)),
            onPressed: () async {
              await Navigator.push(context, fancyRoute(builder: (_) => ChatPage(box: role == 'manager' ? 'وارد' : role)));
              if (mounted) setState(() {});
            });
      });
}

class ChatPage extends StatefulWidget {
  final String box, about;
  const ChatPage({super.key, required this.box, this.about = ''});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  late String box = widget.box;
  late String about = widget.about;
  late bool error = about.isNotEmpty && role == 'manager';
  final text = TextEditingController();

  void post() {
    if (text.text.trim().isEmpty) return;
    msgs.add({
      'box': box, 'from': uid, 'name': userName, 'text': text.text.trim(), 'about': about,
      'error': error, 'fixed': false, 'at': DateTime.now().toUtc().toIso8601String(),
    }).then((_) {}).catchError((e) => msg('تعذر إرسال الرسالة'));
    notifyOthers(box);
    text.clear();
    setState(() {
      error = false;
      about = '';
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(role == 'manager' ? 'مراسلات ال$box' : 'مراسلة معاون المدير')),
        body: Column(children: [
          if (role == 'manager') SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'وارد', label: Text('الواردة')), ButtonSegment(value: 'صادر', label: Text('الصادرة')), ButtonSegment(value: 'أرشيف', label: Text('الأرشيف'))],
              selected: {box},
              onSelectionChanged: (s) => setState(() => box = s.first)),
          Expanded(child: StreamBuilder(
              key: ValueKey(box),
              stream: boxQuery(box).snapshots(),
              builder: (context, snap) {
                final list = [...?snap.data?.docs]..sort((a, b) => '${b.data()['at']}'.compareTo('${a.data()['at']}'));
                if (list.isNotEmpty) seenFile.writeAsStringSync(DateTime.now().toUtc().toIso8601String());
                return ListView(reverse: true, padding: const EdgeInsets.all(8), children: [
                  for (final d in list) bubble(d.id, d.data()),
                ]);
              })),
          if (about.isNotEmpty) Text('بخصوص: $about'),
          SafeArea(child: Row(children: [
            IconButton(tooltip: 'تبليغ خطأ', icon: Icon(Icons.report, color: error ? Colors.red : Colors.grey), onPressed: () => setState(() => error = !error)),
            Expanded(child: TextField(controller: text, minLines: 1, maxLines: 4, decoration: InputDecoration(hintText: error ? 'اكتب الخطأ المطلوب تصحيحه' : 'اكتب رسالة'))),
            IconButton(icon: const Icon(Icons.send), onPressed: post),
          ])),
        ]),
      );

  Widget bubble(String id, Map<String, dynamic> m) => Appear(key: ValueKey(id), child: Align(
      alignment: m['from'] == uid ? Alignment.centerRight : Alignment.centerLeft,
      child: Card(
          color: m['error'] == true ? (m['fixed'] == true ? Colors.green.shade100 : Colors.red.shade100) : null,
          child: Padding(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${m['name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
            if ('${m['about']}'.isNotEmpty) Text('بخصوص: ${m['about']}', style: const TextStyle(color: Colors.blueGrey)),
            Text('${m['text']}'),
            if (m['from'] == uid || role == 'manager') IconButton(
                tooltip: 'حذف الرسالة',
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: () async {
                  final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: const Text('حذف هذه الرسالة؟'), actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
                  ]));
                  if (ok == true) msgs.doc(id).delete().catchError((e) => msg('تعذر الحذف'));
                }),
            if (m['error'] == true) m['fixed'] == true
                ? const Text('✓ تم التصحيح')
                : TextButton(onPressed: () => msgs.doc(id).update({'fixed': true}), child: const Text('تأشير: تم التصحيح')),
          ])))));
}
