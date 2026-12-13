import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'db.dart';

final _df = DateFormat('yyyy-MM-dd');
String fmtDate(DateTime d) => _df.format(d);
DateTime weekStart(DateTime d) => DateTime(d.year, d.month, d.day).subtract(Duration(days: (d.weekday + 1) % 7));
const dayNames = ['السبت', 'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس'];
String curName(String c) => c == 'USD' ? 'دولار' : 'ريال';
String money(double v, String c) => '\${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2)} \${curName(c)}';

Future<void> _build(String title, String sub, List<pw.Widget> body, String file) async {
  final font = pw.Font.ttf(await rootBundle.load('assets/fonts/font.ttf'));
  final logo = pw.MemoryImage((await rootBundle.load('assets/logo.jpeg')).buffer.asUint8List());
  final doc = pw.Document();
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    textDirection: pw.TextDirection.rtl,
    theme: pw.ThemeData.withFont(base: font, bold: font),
    margin: const pw.EdgeInsets.all(28),
    header: (c) => pw.Column(children: [
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Image(logo, height: 55),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          pw.Text('تقييم المستفيدين FMF', style: const pw.TextStyle(fontSize: 13)),
          pw.Text(title, style: const pw.TextStyle(fontSize: 18)),
          pw.Text(sub, style: const pw.TextStyle(fontSize: 10)),
        ]),
      ]),
      pw.Divider(color: PdfColors.green700),
    ]),
    footer: (c) => pw.Align(alignment: pw.Alignment.center,
        child: pw.Text('\${c.pageNumber} / \${c.pagesCount}', style: const pw.TextStyle(fontSize: 9))),
    build: (c) => body,
  ));
  await Printing.sharePdf(bytes: await doc.save(), filename: file);
}

pw.Widget _table(List<String> h, List<List<String>> rows) => pw.TableHelper.fromTextArray(
      headers: h, data: rows, cellAlignment: pw.Alignment.center,
      headerStyle: const pw.TextStyle(color: PdfColors.white, fontSize: 10),
      cellStyle: const pw.TextStyle(fontSize: 10),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.green700),
      oddRowDecoration: const pw.BoxDecoration(color: PdfColors.green50),
    );

Future<void> candidatesPdf(List<Person> list) => _build('المرشحون مرتبين حسب الأولوية',
    'التاريخ: \${fmtDate(DateTime.now())}  |  العدد: \${list.length}', [
      _table(['#', 'الاسم', 'الهاتف', 'الدخل', 'الأبناء', 'المعالون', 'الأولوية %'], [
        for (var i = 0; i < list.length; i++)
          ['\${i + 1}', list[i].name, list[i].phone, money(list[i].income, list[i].income_cur),
           '\${list[i].children}', '\${list[i].others}', list[i].score(Settings.rate, Settings.ceiling).toStringAsFixed(1)]
      ])
    ], 'FMF_candidates.pdf');

Future<void> beneficiariesPdf(List<Person> list) => _build('قائمة المستفيدين', 'التاريخ: \${fmtDate(DateTime.now())}', [
      _table(['#', 'الاسم', 'الهاتف', 'الهوية', 'العمل', 'الأجر اليومي'], [
        for (var i = 0; i < list.length; i++)
          ['\${i + 1}', list[i].name, list[i].phone, list[i].nid, list[i].job, money(list[i].wage, list[i].wage_cur)]
      ])
    ], 'FMF_beneficiaries.pdf');

// تقرير الحضور والمستحقات لكل المستفيدين ضمن فترة
Future<void> attendancePdf(List<Person> list, DateTime from, DateTime to, String label) async {
  final f = fmtDate(from), t = fmtDate(to);
  final rows = <List<String>>[];
  final totals = <String, double>{};
  for (var i = 0; i < list.length; i++) {
    final a = await DB.att(list[i].id!, f, t);
    final pr = a.values.where((v) => v == 1).length;
    final ab = a.values.where((v) => v == 0).length;
    final due = pr * list[i].wage;
    totals[list[i].wage_cur] = (totals[list[i].wage_cur] ?? 0) + due;
    rows.add(['\${i + 1}', list[i].name, '\$pr', '\$ab', money(list[i].wage, list[i].wage_cur), money(due, list[i].wage_cur)]);
  }
  await _build('الحضور والغياب والمستحقات - \$label', 'من \$f إلى \$t', [
    _table(['#', 'الاسم', 'أيام الحضور', 'أيام الغياب', 'الأجر اليومي', 'المستحق'], rows),
    pw.SizedBox(height: 12),
    pw.Text('الإجمالي: \${totals.entries.map((e) => money(e.value, e.key)).join(' + ')}'),
  ], 'FMF_attendance_\$f.pdf');
}

// ملف فردي
Future<void> personalPdf(Person p, DateTime from, DateTime to, String label) async {
  final f = fmtDate(from), t = fmtDate(to);
  final a = await DB.att(p.id!, f, t);
  final days = a.keys.toList()..sort();
  final pr = a.values.where((v) => v == 1).length;
  pw.Widget? photo;
  if (p.photo.isNotEmpty && File(p.photo).existsSync()) {
    photo = pw.Image(pw.MemoryImage(File(p.photo).readAsBytesSync()), width: 80, height: 80, fit: pw.BoxFit.cover);
  }
  await _build('ملف المستفيد - \$label', 'من \$f إلى \$t', [
    pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text('الاسم: \${p.name}'),
        pw.Text('الهاتف: \${p.phone}'),
        pw.Text('رقم الهوية: \${p.nid}'),
        pw.Text('العمل: \${p.job}'),
        pw.Text('الأجر اليومي: \${money(p.wage, p.wage_cur)}'),
      ]),
      if (photo != null) photo,
    ]),
    pw.SizedBox(height: 10),
    _table(['اليوم', 'التاريخ', 'الحالة'], [
      for (final d in days)
        [dayNames[(DateTime.parse(d).weekday + 1) % 7 % 6], d, a[d] == 1 ? 'حاضر' : 'غائب']
    ]),
    pw.SizedBox(height: 10),
    pw.Text('أيام الحضور: \$pr  |  أيام الغياب: \${a.length - pr}'),
    pw.Text('المستحق: \${money(pr * p.wage, p.wage_cur)}'),
  ], 'FMF_\${p.name}_\$f.pdf');
}
