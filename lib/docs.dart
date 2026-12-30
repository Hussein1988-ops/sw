import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'main.dart';
import 'tools.dart';

const office = ['جمهورية العراق', 'محافظة المثنى', 'قائمقامية قضاء السماوة'];

Future<void> shareFile(String name, List<int> bytes) async {
  final f = File('${(await getTemporaryDirectory()).path}/$name');
  await f.writeAsBytes(bytes);
  await Share.shareXFiles([XFile(f.path)]);
}

// صفحة PDF رسمية بترويسة وشعار وأرقام صفحات
Future<void> officialPdf(String name, List<pw.Widget> Function() body, {bool wide = false}) async {
  final font = pw.Font.ttf(await rootBundle.load('assets/Amiri-Regular.ttf'));
  final logo = pw.MemoryImage((await rootBundle.load('assets/logo.png')).buffer.asUint8List());
  final doc = pw.Document();
  doc.addPage(pw.MultiPage(
    pageFormat: wide ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
    textDirection: pw.TextDirection.rtl,
    theme: pw.ThemeData.withFont(base: font, bold: font),
    header: (_) => pw.Column(children: [
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Column(children: [for (final t in office) pw.Text(t, style: const pw.TextStyle(fontSize: 14))]),
        pw.Image(logo, height: 70),
      ]),
      pw.Divider(thickness: 1.5),
    ]),
    footer: (c) => pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
      pw.Text('طبع بواسطة: $userName - ${fmt(DateTime.now())}', style: const pw.TextStyle(fontSize: 9)),
      pw.Text('صفحة ${c.pageNumber} من ${c.pagesCount}', style: const pw.TextStyle(fontSize: 9)),
    ]),
    build: (_) => body(),
  ));
  await shareFile(name, await doc.save());
}

Future<void> bookPdf(Map b, Map<String, Uint8List> pics) {
  const labels = {'no': 'رقم السجل', 'ref': 'رقم الكتاب', 'date': 'التاريخ', 'subject': 'الموضوع', 'party': 'الجهة', 'clerk': 'المسجِّل', 'receiver': 'المستلم', 'note': 'ملاحظات', 'status': 'الحالة', 'priority': 'الأهمية', 'to': 'محال إلى', 'action': 'الإجراء', 'kind': 'نوع الوارد', 'title': 'اسم الكتاب', 'custody': 'مكان الكتاب', 'custodyLog': 'مسار الكتاب', 'directive': 'توجيه المدير', 'due': 'آخر موعد', 'arcReceived': 'تم الاستلام', 'arcArchived': 'تمت الأرشفة', 'arcDelivered': 'سُلّم للأرشيف الورقي', 'arcKeeper': 'موظف الأرشيف'};
  return officialPdf('book_${b['no']}.pdf', () => [
        pw.Center(child: pw.Text('بطاقة كتاب ${b['type']}', style: const pw.TextStyle(fontSize: 18))),
        pw.SizedBox(height: 10),
        pw.Table(border: pw.TableBorder.all(width: .6), columnWidths: const {0: pw.FlexColumnWidth(3), 1: pw.FlexColumnWidth(1)}, children: [
          for (final e in labels.entries)
            if ('${b[e.key] ?? ''}'.isNotEmpty)
              pw.TableRow(children: [
                for (final t in ['${b[e.key]}', e.value]) pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(t)),
              ]),
        ]),
        for (final p in pics.entries) ...[
          pw.SizedBox(height: 12),
          pw.Text(photos[p.key] ?? ''),
          pw.Image(pw.MemoryImage(p.value), height: 320),
        ],
      ]);
}

Future<void> listPdf(String type, List<Map<String, dynamic>> list) => officialPdf('list.pdf', () => [
      pw.Center(child: pw.Text('سجل ال$type - العدد: ${list.length}', style: const pw.TextStyle(fontSize: 18))),
      pw.SizedBox(height: 8),
      pw.TableHelper.fromTextArray(
          cellAlignment: pw.Alignment.centerRight,
          headers: ['المستلم', 'المسجِّل', 'الجهة', 'الموضوع', 'التاريخ', 'رقم الكتاب', 'رقم السجل', 'ت'],
          data: [for (final (i, b) in list.indexed) [b['receiver'], b['clerk'], b['party'], b['subject'], b['date'], b['ref'], b['no'], '${i + 1}']]),
    ], wide: true);

// ملف Word حقيقي (docx) باتجاه من اليمين لليسار
List<int> docx(List<(String, String, int)> paragraphs) {
  const esc = HtmlEscape(HtmlEscapeMode.element);
  const w = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"';
  final body = paragraphs.map((p) {
    final (text, align, size) = p;
    return '<w:p><w:pPr><w:bidi/><w:jc w:val="$align"/><w:spacing w:after="160"/></w:pPr><w:r><w:rPr><w:rFonts w:ascii="Simplified Arabic" w:hAnsi="Simplified Arabic" w:cs="Simplified Arabic"/><w:sz w:val="$size"/><w:szCs w:val="$size"/><w:rtl/></w:rPr><w:t xml:space="preserve">${esc.convert(text)}</w:t></w:r></w:p>';
  }).join();
  final files = {
    '[Content_Types].xml': '<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>',
    '_rels/.rels': '<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>',
    'word/document.xml': '<?xml version="1.0" encoding="UTF-8"?><w:document $w><w:body>$body<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134"/><w:bidi/></w:sectPr></w:body></w:document>',
  };
  final zip = Archive();
  files.forEach((name, text) {
    final bytes = utf8.encode(text);
    zip.addFile(ArchiveFile(name, bytes.length, bytes));
  });
  return ZipEncoder().encode(zip)!;
}

class DraftPage extends StatefulWidget {
  const DraftPage({super.key});
  @override
  State<DraftPage> createState() => _DraftPageState();
}

class _DraftPageState extends State<DraftPage> {
  String kind = 'مسودة كتاب';
  static const labels = {'no': 'العدد', 'to': 'إلى', 'subject': 'الموضوع', 'body': 'نص الكتاب أو المطالعة', 'name': 'اسم الموقّع', 'title': 'العنوان الوظيفي'};
  final f = {for (final k in labels.keys) k: TextEditingController(text: k == 'name' ? userName : '')};

  String v(String k) => f[k]!.text.trim();
  List<String> get lines => v('body').split('\n');

  Future<void> word() => shareFile('draft_${DateTime.now().millisecondsSinceEpoch}.docx', docx([
        for (final t in office) (t, 'left', 28),
        ('العدد: ${v('no')}', 'left', 28),
        ('التاريخ: ${fmt(DateTime.now())}', 'left', 28),
        (kind, 'center', 36),
        ('إلى / ${v('to')}', 'center', 32),
        ('م / ${v('subject')}', 'center', 32),
        for (final l in lines) (l, 'both', 30),
        ('', 'left', 30),
        (v('name'), 'right', 30),
        (v('title'), 'right', 28),
      ]));

  Future<void> pdf() => officialPdf('draft.pdf', () => [
        pw.Text('العدد: ${v('no')}     التاريخ: ${fmt(DateTime.now())}'),
        pw.SizedBox(height: 10),
        for (final t in [kind, 'إلى / ${v('to')}', 'م / ${v('subject')}']) pw.Center(child: pw.Text(t, style: const pw.TextStyle(fontSize: 17))),
        pw.SizedBox(height: 14),
        for (final l in lines) pw.Paragraph(text: l, style: const pw.TextStyle(fontSize: 14, lineSpacing: 4)),
        pw.SizedBox(height: 30),
        pw.Align(alignment: pw.Alignment.centerLeft, child: pw.Column(children: [pw.Text(v('name')), pw.Text(v('title'))])),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('المسودات والمطالعات')),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'مسودة كتاب', label: Text('مسودة كتاب')), ButtonSegment(value: 'مطالعة', label: Text('مطالعة'))],
              selected: {kind},
              onSelectionChanged: (s) => setState(() => kind = s.first)),
          for (final e in labels.entries)
            Padding(padding: const EdgeInsets.only(top: 10), child: TextField(controller: f[e.key], minLines: e.key == 'body' ? 8 : 1, maxLines: e.key == 'body' ? null : 1, decoration: InputDecoration(labelText: e.value, alignLabelWithHint: true))),
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: word, icon: const Icon(Icons.description), label: const Text('تصدير Word')),
          OutlinedButton.icon(onPressed: pdf, icon: const Icon(Icons.picture_as_pdf), label: const Text('طباعة / تصدير PDF')),
        ]),
      );
}
