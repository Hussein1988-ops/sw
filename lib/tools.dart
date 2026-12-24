import 'package:flutter/material.dart';

String fmt(DateTime d) => '${d.year}/${d.month}/${d.day}';

DateTime? parseDate(Object? s) {
  final p = '$s'.split('/').map(int.tryParse).toList();
  if (p.length != 3 || p.contains(null)) return null;
  final d = DateTime(p[0]!, p[1]!, p[2]!);
  return d.month == p[1] && d.day == p[2] ? d : null;
}

// قوائم اليوم والشهر والسنة
class DateRow extends StatelessWidget {
  final TextEditingController date;
  final bool lockYear;
  final ValueChanged<int> onYear;
  const DateRow({super.key, required this.date, required this.lockYear, required this.onYear});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: date,
      builder: (context, value, _) {
        final p = value.text.split('/').map((x) => int.tryParse(x) ?? 1).toList();
        while (p.length < 3) {
          p.add(1);
        }
        Widget box(int i, String label, int from, int to) => Expanded(child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: InputDecorator(
                decoration: InputDecoration(labelText: label),
                child: DropdownButtonHideUnderline(child: DropdownButton<int>(
                    isDense: true,
                    isExpanded: true,
                    menuMaxHeight: 320,
                    value: p[i].clamp(from, to).toInt(),
                    items: [for (var v = from; v <= to; v++) DropdownMenuItem(value: v, child: Text('$v'))],
                    onChanged: i == 0 && lockYear ? null : (v) {
                      p[i] = v!;
                      date.text = p.join('/');
                      if (i == 0) onYear(v);
                    })))));
        return Row(children: [box(2, 'اليوم', 1, 31), box(1, 'الشهر', 1, 12), box(0, 'السنة', 2026, 3420)]);
      });
}

// محاولة استخراج الرقم والتاريخ والموضوع من نص مقروء
Map<String, String> parseRegister(String raw) {
  final text = raw.replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}');
  final out = <String, String>{};
  final d = RegExp(r'(\d{1,4})\s*[/\-]\s*(\d{1,2})\s*[/\-]\s*(\d{1,4})').firstMatch(text);
  if (d != null) {
    var y = int.parse(d[1]!), day = int.parse(d[3]!);
    if (day > 31) {
      final t = y;
      y = day;
      day = t;
    }
    final date = '$y/${int.parse(d[2]!)}/$day';
    if (y >= 2026 && y <= 3420 && parseDate(date) != null) out['date'] = date;
  }
  final rest = d == null ? text : text.replaceFirst(d[0]!, ' ');
  final n = RegExp(r'\b\d{1,6}\b').firstMatch(rest);
  if (n != null) out['no'] = n[0]!;
  final lines = rest.split('\n').map((l) => l.replaceAll(RegExp(r'[^\u0621-\u064A ]'), '').trim()).where((l) => l.length > 3).toList();
  lines.sort((a, b) => b.length.compareTo(a.length));
  if (lines.isNotEmpty) out['subject'] = lines.first;
  return out;
}
