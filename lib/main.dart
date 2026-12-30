import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'anim.dart';
import 'config.dart';
import 'office.dart';
import 'push.dart';
import 'tools.dart';
import 'docs.dart';
import 'update.dart';
import 'archive.dart';
import 'package:archive/archive_io.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tesseract_ocr/flutter_tesseract_ocr.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

late Directory dir;
String userName = '', role = '';
final messenger = GlobalKey<ScaffoldMessengerState>();
const credit = 'تم التطوير بواسطة حسين عبد المجيد\n© amulie92';
const photos = {'register': 'صورة السجل', 'letter': 'صورة الكتاب', 'sign': 'صورة اسم المستلم', 'archived': 'صورة الكتاب وهو مؤرشف'};

final col = FirebaseFirestore.instance.collection('books');
String get uid => FirebaseAuth.instance.currentUser!.uid;
String idOf(Map b) => '${b['type']}_${'${b['date']}'.split('/').first}_${b['no']}';
void msg(String t) => messenger.currentState?.showSnackBar(SnackBar(content: Text(t)));
File get pinFile => File('${dir.path}/pin.txt');

// لا ننتظر رد الخادم حتى يعمل الحفظ بدون إنترنت
void send(WriteBatch batch) {
  batch.commit().catchError((e) => msg('رفض الخادم العملية: قد يكون رقم السجل مسجلاً أو لا تملك صلاحية'));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  dir = await getApplicationDocumentsDirectory();
  await Firebase.initializeApp(options: firebaseOptions);
  startPush();
  runApp(MaterialApp(
    title: 'الصادرة والواردة',
    debugShowCheckedModeBanner: false,
    scaffoldMessengerKey: messenger,
    theme: ThemeData(
      colorSchemeSeed: const Color(0xFF00796B),
      scaffoldBackgroundColor: const Color(0xFFF1F6F8),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
    ),
    builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: Lock(child: w!)),
    home: Splash(child: StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (c, s) => s.data == null ? const Login() : Gate(key: ValueKey(s.data!.uid)),
    )),
  ));
}

// المعرّف: [الصلاحية، الاسم] - غيّر الاسم كما تريد
const accounts = {
  'mIeup7dBNqW7ziEOvDnQIiDWfBZ2': ['أرشيف', 'رضا ياس خضير'],
  'AjZbUQWBSiMymDxVlPZyOmlWhaf1': ['صادر', 'محمد عبدالله نجم'],
  '2tkhbOg5Z5XvXhXa42zc28HoYE22': ['صادر', 'هادي كلف'],
  'il4PYl6XLehvpgvkj73G2qQIU902': ['وارد', 'بنين'],
  'bsX8RwizfwcFXm7fLXLNSVU18Ov1': ['وارد', 'بنين'],
  'pdYUSsIFTSeXhLbC6S0dV9eSVEJ2': ['manager', 'حسين عبد المجيد'],
};

bool canWrite(Object? type) => role == 'manager' || role == type;

class Gate extends StatelessWidget {
  const Gate({super.key});
  @override
  Widget build(BuildContext context) {
    final a = accounts[uid];
    if (a == null) {
      return Scaffold(body: Center(child: TextButton(
          onPressed: FirebaseAuth.instance.signOut, child: const Text('الحساب غير مخوّل - خروج'))));
    }
    role = a[0];
    final custom = FirebaseAuth.instance.currentUser?.displayName ?? '';
    userName = custom.isEmpty ? a[1] : custom;
    return const Home();
  }
}

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final mail = TextEditingController(), pass = TextEditingController();

  Future<void> login() async {
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: mail.text.trim(), password: pass.text);
    } catch (_) {
      msg('تعذر الدخول. تأكد من البريد وكلمة المرور والإنترنت');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: GradientBg(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Appear(index: 8, child: Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
          const FloatingLogo(size: 150),
          const Text('قائمقامية قضاء السماوة', style: TextStyle(fontSize: 18)),
          const Text('نظام الصادرة والواردة', style: TextStyle(fontSize: 24)),
          TextField(controller: mail, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'البريد')),
          TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور')),
          const SizedBox(height: 16),
          FilledButton(onPressed: login, child: const Text('دخول')),
          const SizedBox(height: 24),
          const Text(credit, textAlign: TextAlign.center),
        ]))))))),
      );
}

class PinPad extends StatefulWidget {
  final String title;
  final void Function(String) onDone;
  const PinPad({super.key, required this.title, required this.onDone});
  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String v = '';
  @override
  Widget build(BuildContext context) => Material(child: SafeArea(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(widget.title, style: const TextStyle(fontSize: 20)),
        Text('●' * v.length + '○' * (4 - v.length), style: const TextStyle(fontSize: 32)),
        SizedBox(width: 260, child: GridView.count(crossAxisCount: 3, shrinkWrap: true, childAspectRatio: 1.4, children: [
          for (final k in ['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', '⌫'])
            TextButton(
              onPressed: k.isEmpty ? null : () {
                setState(() => v = k == '⌫' ? (v.isEmpty ? v : v.substring(0, v.length - 1)) : v + k);
                if (v.length == 4) {
                  final pin = v;
                  setState(() => v = '');
                  widget.onDone(pin);
                }
              },
              child: Text(k, style: const TextStyle(fontSize: 24))),
        ])),
        if (widget.title == 'أدخل الرمز') TextButton(
          onPressed: () async {
            if (pinFile.existsSync()) pinFile.deleteSync();
            await FirebaseAuth.instance.signOut();
          },
          child: const Text('نسيت الرمز (تسجيل خروج)')),
      ])));
}

class Lock extends StatefulWidget {
  final Widget child;
  const Lock({super.key, required this.child});
  @override
  State<Lock> createState() => _LockState();
}

class _LockState extends State<Lock> with WidgetsBindingObserver {
  bool locked = pinFile.existsSync();
  DateTime? left;
  int wrong = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FirebaseAuth.instance.authStateChanges().listen((u) {
      if (u == null && mounted) setState(() => locked = false);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) left = DateTime.now();
    // يقفل بعد دقيقة خارج البرنامج
    if (s == AppLifecycleState.resumed && left != null && DateTime.now().difference(left!).inSeconds > 60 && pinFile.existsSync()) {
      setState(() => locked = true);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        widget.child,
        if (locked) Positioned.fill(child: Shake(count: wrong, child: PinPad(title: 'أدخل الرمز', onDone: (p) {
          if (p == pinFile.readAsStringSync()) {
            setState(() => locked = false);
          } else {
            setState(() => wrong++);
            HapticFeedback.heavyImpact();
            msg('الرمز غير صحيح');
          }
        }))),
      ]);
}

Future<Map<String, Uint8List>> loadPhotos(String id) async {
  final q = await col.doc(id).collection('photos').get();
  return {for (final d in q.docs) d.id: (d['data'] as Blob).bytes};
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  String type = role == 'manager' ? 'صادر' : role, query = '';
  List<Map<String, dynamic>> books = [];
  bool pending = false, busy = false;
  // كل مسؤول يجلب قسمه فقط
  final stream = (role == 'manager' ? col : col.where('type', isEqualTo: role)).snapshots(includeMetadataChanges: true);
  String filter = 'الكل';
  bool old = false;

  Future<void> open([Map<String, dynamic>? b]) => Navigator.push(
      context, fancyRoute(builder: (_) => Edit(type: b?['type'] ?? type, book: b, books: books, archive: old && b == null)));

  Future<void> backup() async {
    final tmp = await getTemporaryDirectory();
    final path = '${tmp.path}/backup_${DateTime.now().millisecondsSinceEpoch}.zip';
    final zip = ZipFileEncoder()..create(path);
    final out = <Map<String, dynamic>>[];
    for (final b in books) {
      final m = {...b};
      for (final e in (await loadPhotos(idOf(b))).entries) {
        final name = '${e.key}_${out.length}.jpg';
        final f = await File('${tmp.path}/$name').writeAsBytes(e.value);
        await zip.addFile(f, name);
        m[e.key] = name;
      }
      out.add(m);
    }
    final data = await File('${tmp.path}/data.json').writeAsString(jsonEncode(out));
    await zip.addFile(data, 'data.json');
    zip.close();
    await Share.shareXFiles([XFile(path)]);
  }

  // يقبل نسخ الإصدار الأول والثاني
  Future<void> restore() async {
    final pick = await FilePicker.platform.pickFiles();
    final path = pick?.files.single.path;
    if (path == null) return;
    final zip = ZipDecoder().decodeBytes(await File(path).readAsBytes());
    final files = {for (final f in zip.files) f.name.split('/').last: f.content as List<int>};
    final list = jsonDecode(utf8.decode(files['data.json']!)) as List;
    var added = 0;
    for (var i = 0; i < list.length; i++) {
      final m = Map<String, dynamic>.from(list[i]);
      final id = idOf(m);
      if (!canWrite(m['type']) || books.any((x) => idOf(x) == id)) continue;
      final batch = FirebaseFirestore.instance.batch();
      for (final k in photos.keys) {
        final bytes = files['${m.remove(k)}'];
        if (bytes != null && bytes.length < 950000) {
          batch.set(col.doc(id).collection('photos').doc(k), {'data': Blob(Uint8List.fromList(bytes))});
        } else if (bytes != null) {
          msg('صورة كبيرة لم ترفع: كتاب رقم ${m['no']}');
        }
      }
      m['createdBy'] = uid;
      m['createdAt'] ??= DateTime.now().add(Duration(milliseconds: i)).toIso8601String();
      batch.set(col.doc(id), m);
      send(batch);
      added++;
    }
    msg('تم استرجاع $added كتاب');
  }

  Future<void> report() async {
    final kind = await showDialog<String>(context: context, builder: (c) => SimpleDialog(title: const Text('نوع التقرير'), children: [
      for (final x in ['يومي', 'أسبوعي', 'شهري']) SimpleDialogOption(onPressed: () => Navigator.pop(c, x), child: Text(x)),
    ]));
    if (kind == null || !mounted) return;
    final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2026), lastDate: DateTime(3420, 12, 31));
    if (d == null) return;
    // الأسبوع من الأحد إلى السبت
    final from = kind == 'يومي' ? d : kind == 'أسبوعي' ? DateTime(d.year, d.month, d.day - d.weekday % 7) : DateTime(d.year, d.month);
    final to = kind == 'يومي' ? d : kind == 'أسبوعي' ? DateTime(from.year, from.month, from.day + 6) : DateTime(d.year, d.month + 1, 0);
    bool inRange(Map b) {
      final x = parseDate(b['date']);
      return x != null && !x.isBefore(from) && !x.isAfter(to);
    }
    final font = pw.Font.ttf(await rootBundle.load('assets/Amiri-Regular.ttf'));
    final doc = pw.Document();
    final logo = pw.MemoryImage((await rootBundle.load('assets/logo.png')).buffer.asUint8List());
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      textDirection: pw.TextDirection.rtl,
      theme: pw.ThemeData.withFont(base: font, bold: font),
      footer: (_) => pw.Text(credit.replaceAll('\n', ' - ')),
      build: (_) => [
        pw.Center(child: pw.Image(logo, height: 70)),
        for (final t in ['صادر', 'وارد', 'أرشيف'].where(canWrite)) ...[
          pw.Text('تقرير $kind لل$t من ${fmt(from)} إلى ${fmt(to)} - العدد: ${books.where((b) => b['type'] == t && inRange(b)).length}', style: const pw.TextStyle(fontSize: 16)),
          pw.TableHelper.fromTextArray(
            cellAlignment: pw.Alignment.centerRight,
            headers: ['المستلم', 'المسجِّل', 'الجهة', 'الموضوع', 'التاريخ', 'رقم الكتاب', 'رقم السجل', 'التسلسل'],
            data: [
              for (final (i, b) in books.where((b) => b['type'] == t).indexed)
                if (inRange(b))
                  [b['receiver'], b['clerk'], b['party'], b['subject'], b['date'], b['ref'], b['no'], '${i + 1}'],
            ]),
          pw.SizedBox(height: 20),
        ],
      ],
    ));
    final f = File('${(await getTemporaryDirectory()).path}/report_${fmt(from).replaceAll('/', '-')}_${fmt(to).replaceAll('/', '-')}.pdf');
    await f.writeAsBytes(await doc.save());
    await Share.shareXFiles([XFile(f.path)]);
  }

  Future<void> menu(String v) async {
    if (v == 'pin') {
      await Navigator.push(context, fancyRoute(builder: (c) => PinPad(title: 'رمز جديد من 4 أرقام', onDone: (p) {
        pinFile.writeAsStringSync(p);
        Navigator.pop(c);
        msg('تم تفعيل القفل');
      })));
    } else if (v == 'out') {
      if (pending) return msg('توجد كتب لم تتم مزامنتها، اتصل بالإنترنت أولاً');
      if (pinFile.existsSync()) pinFile.deleteSync();
      await FirebaseAuth.instance.signOut();
    } else if (v == 'draft') {
      Navigator.push(context, fancyRoute(builder: (_) => const DraftPage()));
    } else if (v == 'list') {
      await listPdf(type, books.where((b) => b['type'] == type).toList());
    } else if (v == 'name') {
      final c = TextEditingController(text: userName);
      final n = await showDialog<String>(context: context, builder: (d) => AlertDialog(title: const Text('اسم الموظف'), content: TextField(controller: c), actions: [
        FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('حفظ')),
      ]));
      if (n == null || n.isEmpty) return;
      try {
        await FirebaseAuth.instance.currentUser!.updateDisplayName(n);
        if (mounted) setState(() => userName = n);
      } catch (_) {
        msg('يحتاج تغيير الاسم إلى إنترنت');
      }
    } else if (v == 'update') {
      await checkUpdate(context);
    } else if (v == 'info') {
      showDialog(context: context, builder: (_) => AlertDialog(content: Text('$userName\n\n$credit', textAlign: TextAlign.center)));
    } else {
      setState(() => busy = true);
      try {
        await {'backup': backup, 'restore': restore, 'pdf': report}[v]!();
      } catch (_) {
        msg('تعذرت العملية، تأكد من الإنترنت والملف');
      }
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          books = [for (final d in snap.data?.docs ?? []) d.data()];
          books.sort((a, b) => '${a['createdAt']}'.compareTo('${b['createdAt']}'));
          pending = snap.data?.metadata.hasPendingWrites ?? false;
          final all = books.where((b) => b['type'] == type).toList();
          final list = all.indexed.where((e) => ['no', 'ref', 'subject', 'party', 'clerk', 'receiver', 'date']
              .map((k) => e.$2[k]).join(' ').contains(query.trim()) && (type != 'وارد' || matches(e.$2, filter)) && (!old || e.$2['archive'] == true)).toList().reversed.toList();
          return ExitGuard(child: Scaffold(
            appBar: AppBar(
              foregroundColor: Colors.white,
              flexibleSpace: AnimatedContainer(duration: const Duration(milliseconds: 500), decoration: BoxDecoration(gradient: typeGradient(type))),
              title: Row(children: [const Logo(size: 38), const SizedBox(width: 8), Flexible(child: Text(role == 'manager' ? 'كل الأقسام' : 'قسم ال$role'))]),
              actions: [
              const MsgButton(),
              if (type == 'أرشيف') IconButton(tooltip: 'الأرشفة', icon: const Icon(Icons.inventory_2), onPressed: () => Navigator.push(context, fancyRoute(builder: (_) => ArchivePage(books: books, open: open)))),
              Icon(pending ? Icons.cloud_upload : Icons.cloud_done),
              PopupMenuButton<String>(onSelected: menu, itemBuilder: (_) => [
                for (final e in const {'pdf': 'تقرير PDF', 'list': 'طباعة السجل PDF', 'draft': 'مسودة أو مطالعة', 'name': 'اسم الموظف', 'update': 'تحديث البرنامج', 'backup': 'نسخة احتياطية', 'restore': 'استرجاع نسخة', 'pin': 'تعيين رمز القفل', 'info': 'حول', 'out': 'تسجيل الخروج'}.entries)
                  PopupMenuItem(value: e.key, child: Text(e.value)),
              ]),
            ]),
            body: Column(children: [
              if (busy || !snap.hasData) const LinearProgressIndicator(),
              Padding(padding: const EdgeInsets.all(12), child: TextField(
                decoration: const InputDecoration(hintText: 'بحث', prefixIcon: Icon(Icons.search), border: OutlineInputBorder()),
                onChanged: (v) => setState(() => query = v))),
              Greeting(type: type),
              Stats(type: type, count: all.length, last: all.isEmpty ? '-' : '${all.last['no']}'),
              FilterChip(label: Text('سجل ال$type للأشهر السابقة'), selected: old, onSelected: (v) => setState(() => old = v)),
              if (type == 'وارد') FilterBar(books: all, selected: filter, onSelect: (f) => setState(() => filter = f)),
              Expanded(child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                child: ListView(key: ValueKey(type), padding: const EdgeInsets.fromLTRB(8, 8, 8, 90), children: [
                  for (final (n, (i, b)) in list.indexed)
                    Appear(key: ValueKey(idOf(b)), index: n, child: Pressable(child: Card(child: ListTile(
                      leading: CircleAvatar(backgroundColor: typeColor(type), foregroundColor: Colors.white, child: Text('${b['no']}')),
                      title: Text('${b['subject']}'),
                      trailing: type == 'أرشيف' ? arcBadge(b) : null,
                      subtitle: Text('${b['party']}  |  ${b['date']}  |  تسلسل ${i + 1}${type == 'وارد' ? '\n${b['custody'] ?? custodies.first} • ${b['status'] ?? 'جديد'} • ${b['priority'] ?? 'عادي'}${matches(b, 'متأخر') ? ' • متأخر ⚠' : ''}' : ''}'),
                      onTap: () => open(b))))),
                ]))),
            ]),
            floatingActionButton: !canWrite(type) ? null : FloatingActionButton.extended(backgroundColor: typeColor(type), foregroundColor: Colors.white, onPressed: snap.hasData ? () => open() : null, icon: const Icon(Icons.add), label: Text(old ? 'تسجيل من السجل' : 'إضافة $type')),
            bottomNavigationBar: role != 'manager' ? null : NavigationBar(
              selectedIndex: ['صادر', 'وارد', 'أرشيف'].indexOf(type),
              onDestinationSelected: (i) => setState(() => type = ['صادر', 'وارد', 'أرشيف'][i]),
              destinations: const [
                NavigationDestination(icon: Icon(Icons.outbox), label: 'الصادرة'),
                NavigationDestination(icon: Icon(Icons.inbox), label: 'الواردة'),
                NavigationDestination(icon: Icon(Icons.inventory_2), label: 'الأرشيف'),
              ],
            ),
          ));
        },
      );
}

class Edit extends StatefulWidget {
  final String type;
  final Map<String, dynamic>? book;
  final List<Map<String, dynamic>> books;
  const Edit({super.key, required this.type, this.book, required this.books, this.archive = false});
  final bool archive;
  @override
  State<Edit> createState() => _EditState();
}

class _EditState extends State<Edit> {
  static const labels = {'no': 'رقم السجل', 'ref': 'رقم الكتاب', 'date': 'التاريخ', 'subject': 'الموضوع',
    'party': 'الجهة', 'clerk': 'اسم من سجّل الكتاب', 'receiver': 'اسم المستلم', 'note': 'ملاحظات'};
  final fields = <String, TextEditingController>{};
  final pics = <String, Uint8List>{};
  final changed = <String>{};
  late final arc = arcOf(widget.book);
  late final extra = <String, dynamic>{
    for (final k in ['status', 'priority', 'to', 'action', 'due', 'kind', 'title', 'custody', 'custodyLog', 'directive'])
      if (widget.book?[k] != null) k: widget.book![k],
  };
  bool busy = false;
  final saved = <String>{};
  bool get isArchive => widget.archive || widget.book?['archive'] == true;

  String nextNo(int year) {
    var max = 0;
    for (final x in widget.books) {
      if (x['type'] == widget.type && '${x['date']}'.startsWith('$year/')) {
        final n = int.tryParse('${x['no']}') ?? 0;
        if (n > max) max = n;
      }
    }
    return '${max + 1}';
  }

  Future<void> autoFill() async {
    setState(() => busy = true);
    try {
      final f = File('${(await getTemporaryDirectory()).path}/ocr.jpg');
      await f.writeAsBytes(pics['register']!);
      final found = parseRegister(await FlutterTesseractOcr.extractText(f.path, language: 'ara', args: {'psm': '6'}));
      found.forEach((k, v) => fields[k]!.text = v);
      msg(found.isEmpty ? 'لم تتم القراءة، أدخل البيانات يدوياً' : 'راجع البيانات المقروءة قبل الحفظ');
    } catch (_) {
      msg('تعذرت القراءة، أدخل البيانات يدوياً');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  void initState() {
    super.initState();
    final b = widget.book;
    for (final k in labels.keys) {
      fields[k] = TextEditingController(text: '${b?[k] ?? ''}');
    }
    if (b != null) {
      busy = true;
      loadPhotos(idOf(b)).then((p) {
        if (mounted) setState(() => pics.addAll(p));
      }).catchError((e) => msg('الصور غير متوفرة بدون إنترنت')).whenComplete(() {
        if (mounted) setState(() => busy = false);
      });
    }
    if (b == null) {
      final now = DateTime.now();
      fields['date']!.text = '${now.year}/${now.month}/${now.day}';
      fields['clerk']!.text = userName;
      // ترقيم تلقائي يبدأ من 1 كل سنة
      fields['no']!.text = nextNo(now.year);
    }
  }

  Future<void> take(String key, ImageSource source) async {
    final x = await ImagePicker().pickImage(source: source, imageQuality: 65, maxWidth: 1500, maxHeight: 1500);
    if (x == null) return;
    final bytes = await x.readAsBytes();
    if (bytes.length > 950000) return msg('الصورة كبيرة جداً، صوّرها من جديد');
    if (!mounted) return;
    setState(() {
      pics[key] = bytes;
      changed.add(key);
    });
    if (key == 'sign') await readName(x.path);
  }

  Future<void> readName(String path) async {
    setState(() => busy = true);
    try {
      final text = await FlutterTesseractOcr.extractText(path, language: 'ara', args: {'psm': '6'});
      final clean = text.replaceAll(RegExp(r'[^\u0621-\u064A\s]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
      if (!mounted) return;
      if (clean.isEmpty) {
        msg('لم تتم قراءة الاسم، اكتبه يدوياً');
      } else {
        fields['receiver']!.text = clean;
        msg('راجع اسم المستلم وصححه إن لزم');
      }
    } catch (_) {
      if (mounted) msg('تعذرت قراءة الصورة، اكتب الاسم يدوياً');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> submit() async {
    final data = <String, dynamic>{
      'type': widget.type,
      if (widget.type == 'وارد') ...extra,
      ...arc,
      for (final e in fields.entries) e.key: e.value.text.trim(),
      'createdBy': widget.book?['createdBy'] ?? uid,
      'createdAt': widget.book?['createdAt'] ?? DateTime.now().toIso8601String(),
    };
    if (!RegExp(r'^[0-9٠-٩]+$').hasMatch(data['no']) || data['subject'] == '') return msg('رقم السجل (أرقام) والموضوع مطلوبان');
    data['no'] = data['no'].replaceAllMapped(RegExp('[٠-٩]'), (Match m) => '${m[0]!.codeUnitAt(0) - 0x660}');
    if (isArchive && pics['register'] == null) return msg('صورة صفحة السجل مطلوبة');
    if (!isArchive && widget.type == 'صادر' && (pics['register'] == null || pics['letter'] == null)) return msg('صورة السجل وصورة الكتاب مطلوبتان');
    if (!isArchive && widget.type == 'وارد' && (pics['register'] == null || pics['letter'] == null)) return msg('صورة التسجيل بالسجل وصورة الكتاب مطلوبتان');
    if (parseDate(data['date']) == null) return msg('التاريخ غير صحيح، تأكد من اليوم والشهر');
    final arcError = checkArc(arc, pics.containsKey('archived') || stageOf(widget.book ?? {}) >= 2);
    if (arcError != null) return msg(arcError);
    if (isArchive) data['archive'] = true;
    final id = idOf(data);
    if (widget.book == null && (saved.contains(id) || widget.books.any((x) => idOf(x) == id))) return msg('رقم السجل مستخدم لهذه السنة');
    final batch = FirebaseFirestore.instance.batch()..set(col.doc(id), data);
    for (final k in changed) {
      batch.set(col.doc(id).collection('photos').doc(k), {'data': Blob(pics[k]!)});
    }
    send(batch);
    HapticFeedback.mediumImpact();
    await success(context, 'تم الحفظ', Icons.check_circle, Colors.green);
    if (!mounted) return;
    if (!widget.archive) return Navigator.pop(context);
    // تجهيز السطر التالي من نفس صفحة السجل
    setState(() {
      saved.add(id);
      fields['no']!.text = '${int.parse(data['no']) + 1}';
      for (final k in ['ref', 'subject', 'party', 'receiver', 'note']) {
        fields[k]!.clear();
      }
      pics.removeWhere((k, _) => k != 'register');
      changed..clear()..add('register');
      extra.clear();
      arc.clear();
    });
  }

  Future<void> remove() async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('حذف هذا الكتاب؟'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
      ]));
    if (ok != true) return;
    final doc = col.doc(idOf(widget.book!));
    final batch = FirebaseFirestore.instance.batch()..delete(doc);
    for (final k in photos.keys) {
      batch.delete(doc.collection('photos').doc(k));
    }
    send(batch);
    if (!mounted) return;
    await success(context, 'تم الحذف', Icons.delete_forever, Colors.red);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('${widget.book == null ? 'تسجيل' : 'تعديل'} ${widget.type}'),
            actions: [
              if (widget.book != null) IconButton(tooltip: 'تصدير PDF', icon: const Icon(Icons.picture_as_pdf), onPressed: busy ? null : () => bookPdf(widget.book!, pics)),
              if (widget.book != null) IconButton(
                  tooltip: 'مراسلة بخصوص هذا الكتاب',
                  icon: const Icon(Icons.forum),
                  onPressed: () => Navigator.push(context, fancyRoute(builder: (_) => ChatPage(box: widget.type, about: 'رقم ${widget.book!['no']} - ${widget.book!['subject']}')))),
              if (widget.book != null && role == 'manager') IconButton(icon: const Icon(Icons.delete), onPressed: remove)]),
        body: SingleChildScrollView(padding: const EdgeInsets.all(12), child: Column(children: [
          for (final (n, e) in labels.entries.indexed)
            Appear(index: n, child: Padding(padding: const EdgeInsets.only(bottom: 10), child: e.key == 'date'
                ? DateRow(date: fields['date']!, lockYear: widget.book != null, onYear: (y) {
                    if (widget.book == null) fields['no']!.text = nextNo(y);
                  })
                : TextField(
                controller: fields[e.key], readOnly: widget.book != null && e.key == 'no', decoration: InputDecoration(labelText: labelFor(widget.type, e.key, e.value), border: const OutlineInputBorder())))),
          if (widget.type == 'أرشيف') ArchivePanel(key: ValueKey('arc${saved.length}'), data: arc),
          if (widget.type == 'وارد') WaridPanel(key: ValueKey(saved.length), data: extra),
          if (busy) const LinearProgressIndicator(),
          for (final e in photos.entries.where((e) => widget.type == 'أرشيف' ? e.key == 'letter' || e.key == 'archived' : e.key != 'archived')) Card(child: Column(children: [
            ListTile(title: Text(labelFor(widget.type, e.key, e.value)), trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(icon: const Icon(Icons.photo_camera), onPressed: busy ? null : () => take(e.key, ImageSource.camera)),
              IconButton(icon: const Icon(Icons.photo_library), onPressed: busy ? null : () => take(e.key, ImageSource.gallery)),
            ])),
            if (pics[e.key] != null) Appear(key: ValueKey(pics[e.key].hashCode), child: GestureDetector(
              onTap: () => showDialog(context: context, builder: (_) => Dialog(child: InteractiveViewer(maxScale: 6, child: Image.memory(pics[e.key]!)))),
              child: Image.memory(pics[e.key]!, height: 160))),
          ])),
          if (isArchive && pics['register'] != null)
            OutlinedButton.icon(onPressed: busy ? null : autoFill, icon: const Icon(Icons.auto_fix_high), label: const Text('قراءة البيانات من صورة السجل')),
          const SizedBox(height: 12),
          if (canWrite(widget.type)) SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : submit, child: Text(widget.archive ? 'حفظ والتالي' : 'حفظ الكتاب'))),
        ])),
      );
}
