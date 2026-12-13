import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'db.dart';
import 'pdfs.dart';

const green = Color(0xFF2E9E6B), red = Color(0xFFD62839);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Settings.load();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'تقييم المستفيدين FMF',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: green, secondary: red),
          useMaterial3: true,
          appBarTheme: const AppBarTheme(backgroundColor: green, foregroundColor: Colors.white),
          floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: red, foregroundColor: Colors.white),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Home(),
      );
}

void snack(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));

class Home extends StatelessWidget {
  const Home({super.key});
  @override
  Widget build(BuildContext context) {
    final items = <(String, IconData, Color, Widget)>[
      ('المرشحون', Icons.person_add_alt_1, Colors.orange, const CandidatesPage()),
      ('الترشيح والأولويات', Icons.emoji_events, Colors.purple, const RankingPage()),
      ('المستفيدون', Icons.groups, Colors.blue, const BeneficiariesPage()),
      ('الحضور والغياب', Icons.event_available, Colors.teal, const AttendancePage()),
      ('التقارير', Icons.picture_as_pdf, red, const ReportsPage()),
      ('الإعدادات', Icons.settings, Colors.pink, const SettingsPage()),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('تقييم المستفيدين FMF')),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(12), child: Image.asset('assets/logo.jpeg', height: 110)),
        Expanded(
          child: GridView.count(
            crossAxisCount: 2, padding: const EdgeInsets.all(14), mainAxisSpacing: 14, crossAxisSpacing: 14,
            children: [
              for (final i in items)
                InkWell(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => i.$4)),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [i.$3, i.$3.withOpacity(.6)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(i.$2, size: 52, color: Colors.white),
                      const SizedBox(height: 8),
                      Text(i.$1, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
                    ]),
                  ),
                ),
            ],
          ),
        ),
      ]),
    );
  }
}

Widget avatar(Person x, {double r = 24}) => CircleAvatar(
      radius: r,
      backgroundImage: x.photo.isNotEmpty && File(x.photo).existsSync() ? FileImage(File(x.photo)) : null,
      child: x.photo.isEmpty ? const Icon(Icons.person) : null,
    );

// ---------------- نموذج الإدخال ----------------
class PersonForm extends StatefulWidget {
  final Person person;
  final bool beneficiary;
  const PersonForm(this.person, {this.beneficiary = false, super.key});
  @override
  State<PersonForm> createState() => _PersonFormState();
}

class _PersonFormState extends State<PersonForm> {
  late Person x = widget.person;
  final _k = GlobalKey<FormState>();
  late final c = {
    'name': TextEditingController(text: x.name), 'phone': TextEditingController(text: x.phone),
    'nid': TextEditingController(text: x.nid), 'job': TextEditingController(text: x.job),
    'income': TextEditingController(text: x.income == 0 ? '' : '${x.income}'),
    'wage': TextEditingController(text: x.wage == 0 ? '' : '${x.wage}'),
    'dependents': TextEditingController(text: '${x.dependents}'),
  };

  Future<void> pick(ImageSource s) async {
    final f = await ImagePicker().pickImage(source: s, maxWidth: 800, imageQuality: 80);
    if (f == null) return;
    final dir = await getApplicationDocumentsDirectory();
    final dest = p.join(dir.path, 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await File(f.path).copy(dest);
    setState(() => x.photo = dest);
  }

  Widget counter(String label, int v, void Function(int) set) => Row(children: [
        Expanded(child: Text(label)),
        IconButton(onPressed: v > 0 ? () => setState(() => set(v - 1)) : null, icon: const Icon(Icons.remove_circle, color: red)),
        Text('$v', style: const TextStyle(fontSize: 18)),
        IconButton(onPressed: () => setState(() => set(v + 1)), icon: const Icon(Icons.add_circle, color: green)),
      ]);

  Widget cur(String v, void Function(String) set) => DropdownButton<String>(
        value: v,
        items: const [DropdownMenuItem(value: 'YER', child: Text('ريال يمني')), DropdownMenuItem(value: 'USD', child: Text('دولار'))],
        onChanged: (n) => setState(() => set(n!)),
      );

  Widget tf(String k, String label, {bool num = false, bool req = false, bool phone = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: TextFormField(
          controller: c[k],
          keyboardType: num ? TextInputType.number : (phone ? TextInputType.phone : TextInputType.text),
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          validator: req ? (v) => (v == null || v.trim().isEmpty) ? 'مطلوب' : null : null,
        ),
      );

  Future<void> save() async {
    if (!_k.currentState!.validate()) return;
    x.name = c['name']!.text.trim();
    x.phone = c['phone']!.text.trim();
    x.nid = c['nid']!.text.trim();
    x.job = c['job']!.text.trim();
    x.income = double.tryParse(c['income']!.text) ?? 0;
    x.wage = double.tryParse(c['wage']!.text) ?? 0;
    x.dependents = int.tryParse(c['dependents']!.text) ?? 0;
    await DB.save(x);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(x.id == null ? 'إضافة شخص' : 'تعديل البيانات')),
        body: Form(
          key: _k,
          child: ListView(padding: const EdgeInsets.all(14), children: [
            Center(child: Column(children: [
              avatar(x, r: 54),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                TextButton.icon(onPressed: () => pick(ImageSource.camera), icon: const Icon(Icons.camera_alt), label: const Text('كاميرا')),
                TextButton.icon(onPressed: () => pick(ImageSource.gallery), icon: const Icon(Icons.photo), label: const Text('معرض')),
              ]),
            ])),
            tf('name', 'الاسم', req: true),
            tf('phone', 'رقم الهاتف', phone: true),
            Row(children: [
              Expanded(child: tf('income', 'الدخل الشهري', num: true)),
              const SizedBox(width: 10),
              cur(x.income_cur, (v) => x.income_cur = v),
            ]),
            const Divider(),
            counter('عدد الأبناء الذكور', x.sons, (v) => x.sons = v),
            counter('عدد الأبناء الإناث', x.daughters, (v) => x.daughters = v),
            counter('عدد الزوجات', x.wives, (v) => x.wives = v),
            SwitchListTile(title: const Text('يعيل الأم'), value: x.mother == 1, onChanged: (v) => setState(() => x.mother = v ? 1 : 0)),
            SwitchListTile(title: const Text('يعيل الأب'), value: x.father == 1, onChanged: (v) => setState(() => x.father = v ? 1 : 0)),
            tf('dependents', 'معالون آخرون (عدد)', num: true),
            if (widget.beneficiary) ...[
              const Divider(),
              tf('nid', 'رقم الهوية'),
              tf('job', 'العمل المحدد'),
              Row(children: [
                Expanded(child: tf('wage', 'الأجر اليومي', num: true)),
                const SizedBox(width: 10),
                cur(x.wage_cur, (v) => x.wage_cur = v),
              ]),
            ],
            const SizedBox(height: 10),
            FilledButton.icon(onPressed: save, icon: const Icon(Icons.save), label: const Text('حفظ')),
          ]),
        ),
      );
}

// ---------------- قائمة عامة ----------------
class PeopleList extends StatefulWidget {
  final String status, title;
  const PeopleList(this.status, this.title, {super.key});
  @override
  State<PeopleList> createState() => _PeopleListState();
}

class _PeopleListState extends State<PeopleList> {
  List<Person> list = [];
  String q = '';
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final l = await DB.people(widget.status);
    setState(() => list = l);
  }

  Future<void> open(Person x) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => PersonForm(x, beneficiary: widget.status == 'beneficiary')));
    load();
  }

  @override
  Widget build(BuildContext context) {
    final shown = list.where((e) => e.name.contains(q) || e.phone.contains(q)).toList();
    return Scaffold(
      appBar: AppBar(title: Text('${widget.title} (${list.length})'), actions: [
        if (widget.status == 'beneficiary')
          IconButton(icon: const Icon(Icons.picture_as_pdf), onPressed: () => beneficiariesPdf(list)),
      ]),
      floatingActionButton: widget.status == 'candidate'
          ? FloatingActionButton(onPressed: () => open(Person()), child: const Icon(Icons.add))
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'بحث بالاسم أو الهاتف', border: OutlineInputBorder()),
            onChanged: (v) => setState(() => q = v),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: shown.length,
            itemBuilder: (_, i) {
              final x = shown[i];
              return Card(
                color: Colors.primaries[x.name.hashCode % Colors.primaries.length].shade50,
                child: ListTile(
                  leading: avatar(x),
                  title: Text(x.name),
                  subtitle: Text('${x.phone}  |  دخل: ${money(x.income, x.income_cur)}  |  أبناء: ${x.children}'
                      '${widget.status == 'beneficiary' ? '\nالعمل: ${x.job} | الأجر: ${money(x.wage, x.wage_cur)}' : ''}'),
                  onTap: () => open(x),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: red),
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                          context: context,
                          builder: (d) => AlertDialog(title: Text('حذف ${x.name}؟'), actions: [
                                TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
                                TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('حذف')),
                              ]));
                      if (ok == true) {
                        await DB.delete(x.id!);
                        load();
                      }
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class CandidatesPage extends StatelessWidget {
  const CandidatesPage({super.key});
  @override
  Widget build(BuildContext context) => const PeopleList('candidate', 'المرشحون');
}

class BeneficiariesPage extends StatelessWidget {
  const BeneficiariesPage({super.key});
  @override
  Widget build(BuildContext context) => const PeopleList('beneficiary', 'المستفيدون');
}

// ---------------- الترشيح ----------------
class RankingPage extends StatefulWidget {
  const RankingPage({super.key});
  @override
  State<RankingPage> createState() => _RankingPageState();
}

class _RankingPageState extends State<RankingPage> {
  List<Person> list = [];
  final sel = <int>{};
  final n = TextEditingController(text: '10');

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final l = await DB.people('candidate');
    l.sort((a, b) => b.score(Settings.rate, Settings.ceiling).compareTo(a.score(Settings.rate, Settings.ceiling)));
    setState(() => list = l);
    top();
  }

  void top() {
    final k = int.tryParse(n.text) ?? 0;
    setState(() {
      sel.clear();
      for (var i = 0; i < list.length && i < k; i++) sel.add(list[i].id!);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الترشيح حسب الأولوية'), actions: [
          IconButton(icon: const Icon(Icons.picture_as_pdf), onPressed: () => candidatesPdf(list)),
        ]),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              const Text('عدد المرشحين:  '),
              SizedBox(width: 80, child: TextField(controller: n, keyboardType: TextInputType.number, onChanged: (_) => top(), decoration: const InputDecoration(border: OutlineInputBorder()))),
              const Spacer(),
              FilledButton.icon(
                onPressed: sel.isEmpty
                    ? null
                    : () async {
                        await DB.setStatus(sel.toList(), 'beneficiary');
                        if (mounted) snack(context, 'تم نقل ${sel.length} إلى المستفيدين');
                        load();
                      },
                icon: const Icon(Icons.arrow_forward),
                label: Text('نقل (${sel.length})'),
              ),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: list.length,
              itemBuilder: (_, i) {
                final x = list[i];
                final s = x.score(Settings.rate, Settings.ceiling);
                return Card(
                  color: Color.lerp(Colors.red.shade100, Colors.green.shade100, 1 - s / 100),
                  child: CheckboxListTile(
                    value: sel.contains(x.id),
                    onChanged: (v) => setState(() => v! ? sel.add(x.id!) : sel.remove(x.id)),
                    secondary: avatar(x),
                    title: Text('${i + 1}. ${x.name}'),
                    subtitle: Text('أبناء ${x.children} | معالون ${x.others} | دخل ${money(x.income, x.income_cur)}'),
                    controlAffinity: ListTileControlAffinity.trailing,
                    isThreeLine: false,
                    dense: false,
                    // نسبة الأولوية
                    tileColor: null,
                    selected: false,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    // ignore: deprecated_member_use
                  ),
                );
              },
            ),
          ),
        ]),
      );
}

// ---------------- الحضور ----------------
class AttendancePage extends StatefulWidget {
  const AttendancePage({super.key});
  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  DateTime start = weekStart(DateTime.now());
  List<Person> list = [];
  Map<int, Map<String, int>> data = {};

  @override
  void initState() {
    super.initState();
    load();
  }

  String day(int i) => fmtDate(start.add(Duration(days: i)));

  Future<void> load() async {
    final l = await DB.people('beneficiary');
    final m = <int, Map<String, int>>{};
    for (final x in l) m[x.id!] = await DB.att(x.id!, day(0), day(5));
    setState(() {
      list = l;
      data = m;
    });
  }

  // دورة: غير مسجل -> حاضر -> غائب -> غير مسجل
  Future<void> toggle(Person x, int i) async {
    final d = day(i);
    final cur = data[x.id!]![d];
    if (cur == null) {
      await DB.setAtt(x.id!, d, 1);
    } else if (cur == 1) {
      await DB.setAtt(x.id!, d, 0);
    } else {
      await DB.clearAtt(x.id!, d);
    }
    final a = await DB.att(x.id!, day(0), day(5));
    setState(() => data[x.id!] = a);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الحضور والغياب'), actions: [
          IconButton(icon: const Icon(Icons.picture_as_pdf), onPressed: () => attendancePdf(list, start, start.add(const Duration(days: 5)), 'أسبوعي')),
        ]),
        body: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(icon: const Icon(Icons.chevron_right), onPressed: () { start = start.subtract(const Duration(days: 7)); load(); }),
            Text('${day(0)}  →  ${day(5)}', style: const TextStyle(fontSize: 16)),
            IconButton(icon: const Icon(Icons.chevron_left), onPressed: () { start = start.add(const Duration(days: 7)); load(); }),
          ]),
          const Text('اضغط على الخانة: أخضر = حاضر، أحمر = غائب', style: TextStyle(fontSize: 12)),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SingleChildScrollView(
                child: DataTable(
                  columnSpacing: 14,
                  columns: [const DataColumn(label: Text('الاسم')), for (final d in dayNames) DataColumn(label: Text(d))],
                  rows: [
                    for (final x in list)
                      DataRow(cells: [
                        DataCell(Text(x.name)),
                        for (var i = 0; i < 6; i++)
                          DataCell(
                            Builder(builder: (_) {
                              final v = data[x.id!]?[day(i)];
                              return Container(
                                width: 34, height: 34,
                                decoration: BoxDecoration(
                                    color: v == null ? Colors.grey.shade300 : (v == 1 ? Colors.green : red), shape: BoxShape.circle),
                                child: Icon(v == null ? null : (v == 1 ? Icons.check : Icons.close), color: Colors.white, size: 20),
                              );
                            }),
                            onTap: () => toggle(x, i),
                          ),
                      ]),
                  ],
                ),
              ),
            ),
          ),
        ]),
      );
}

// ---------------- التقارير ----------------
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});
  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  String scope = 'week';
  DateTime date = DateTime.now();
  List<Person> list = [];
  Person? who;

  @override
  void initState() {
    super.initState();
    DB.people('beneficiary').then((l) => setState(() => list = l));
  }

  (DateTime, DateTime, String) range() {
    if (scope == 'week') {
      final s = weekStart(date);
      return (s, s.add(const Duration(days: 5)), 'أسبوعي');
    }
    if (scope == 'month') return (DateTime(date.year, date.month, 1), DateTime(date.year, date.month + 1, 0), 'شهري');
    return (DateTime(2000), DateTime(2100), 'عام');
  }

  @override
  Widget build(BuildContext context) {
    final r = range();
    return Scaffold(
      appBar: AppBar(title: const Text('التقارير')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'week', label: Text('أسبوعي')),
            ButtonSegment(value: 'month', label: Text('شهري')),
            ButtonSegment(value: 'all', label: Text('عام')),
          ],
          selected: {scope},
          onSelectionChanged: (s) => setState(() => scope = s.first),
        ),
        if (scope != 'all')
          ListTile(
            title: Text('التاريخ المرجعي: ${fmtDate(date)}'),
            trailing: const Icon(Icons.calendar_month),
            onTap: () async {
              final d = await showDatePicker(context: context, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime(2100));
              if (d != null) setState(() => date = d);
            },
          ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: list.isEmpty ? null : () => attendancePdf(list, r.$1, r.$2, r.$3),
          icon: const Icon(Icons.groups),
          label: Text('تقرير ${r.$3} لجميع المستفيدين (حضور ومستحقات)'),
        ),
        const Divider(height: 30),
        DropdownButtonFormField<Person>(
          value: who,
          decoration: const InputDecoration(labelText: 'اختر مستفيداً', border: OutlineInputBorder()),
          items: [for (final x in list) DropdownMenuItem(value: x, child: Text(x.name))],
          onChanged: (v) => setState(() => who = v),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: Colors.orange),
          onPressed: who == null ? null : () => personalPdf(who!, r.$1, r.$2, r.$3),
          icon: const Icon(Icons.person),
          label: Text('ملف فردي ${r.$3}'),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: Colors.purple),
          onPressed: list.isEmpty ? null : () => beneficiariesPdf(list),
          icon: const Icon(Icons.list),
          label: const Text('قائمة المستفيدين'),
        ),
      ]),
    );
  }
}

// ---------------- الإعدادات ----------------
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final rate = TextEditingController(text: '${Settings.rate}');
  final ceil = TextEditingController(text: '${Settings.ceiling}');
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الإعدادات')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(controller: rate, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سعر الدولار بالريال اليمني', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: ceil, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'حد الدخل (بالريال) الذي لا تُمنح فوقه نقاط دخل', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              Settings.rate = double.tryParse(rate.text) ?? Settings.rate;
              Settings.ceiling = double.tryParse(ceil.text) ?? Settings.ceiling;
              await Settings.save();
              if (mounted) snack(context, 'تم الحفظ');
            },
            child: const Text('حفظ'),
          ),
        ]),
      );
}
