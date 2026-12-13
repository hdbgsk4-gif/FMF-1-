import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class Person {
  int? id;
  String name, phone, photo, nid, job, status, income_cur, wage_cur;
  double income, wage;
  int sons, daughters, wives, mother, father, dependents;
  Person({this.id, this.name = '', this.phone = '', this.photo = '', this.nid = '', this.job = '',
      this.status = 'candidate', this.income_cur = 'YER', this.wage_cur = 'YER', this.income = 0,
      this.wage = 0, this.sons = 0, this.daughters = 0, this.wives = 0, this.mother = 0, this.father = 0,
      this.dependents = 0});

  Map<String, Object?> toMap() => {
        'id': id, 'name': name, 'phone': phone, 'photo': photo, 'nid': nid, 'job': job, 'status': status,
        'income': income, 'income_cur': income_cur, 'wage': wage, 'wage_cur': wage_cur,
        'sons': sons, 'daughters': daughters, 'wives': wives, 'mother': mother, 'father': father,
        'dependents': dependents
      };
  static Person fromMap(Map<String, Object?> m) => Person(
        id: m['id'] as int?, name: m['name'] as String, phone: m['phone'] as String,
        photo: m['photo'] as String, nid: m['nid'] as String, job: m['job'] as String,
        status: m['status'] as String, income: (m['income'] as num).toDouble(),
        income_cur: m['income_cur'] as String, wage: (m['wage'] as num).toDouble(),
        wage_cur: m['wage_cur'] as String, sons: m['sons'] as int, daughters: m['daughters'] as int,
        wives: m['wives'] as int, mother: m['mother'] as int, father: m['father'] as int,
        dependents: m['dependents'] as int);

  int get children => sons + daughters;
  int get others => wives + mother + father + dependents;

  // الأولوية: الأبناء 10 نقاط (حتى 6) + المعالون 8 نقاط (حتى 6) + الدخل حتى 40 نقطة. الحد الأعلى 148
  double score(double rate, double ceiling) {
    final inc = income_cur == 'USD' ? income * rate : income;
    final incPts = 40 * (1 - (inc / ceiling)).clamp(0.0, 1.0);
    final s = (children.clamp(0, 6)) * 10 + (others.clamp(0, 6)) * 8 + incPts;
    return s / 148 * 100;
  }
}

class Settings {
  static double rate = 1600; // سعر الدولار بالريال
  static double ceiling = 200000; // دخل بالريال لا يحصل فوقه على نقاط دخل
  static Future<void> load() async {
    final s = await SharedPreferences.getInstance();
    rate = s.getDouble('rate') ?? 1600;
    ceiling = s.getDouble('ceiling') ?? 200000;
  }
  static Future<void> save() async {
    final s = await SharedPreferences.getInstance();
    await s.setDouble('rate', rate);
    await s.setDouble('ceiling', ceiling);
  }
}

class DB {
  static Database? _db;
  static Future<Database> get db async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'fmf.db');
    _db = await openDatabase(path, version: 1, onCreate: (d, v) async {
      await d.execute('''CREATE TABLE people(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, phone TEXT,
        photo TEXT, nid TEXT, job TEXT, status TEXT, income REAL, income_cur TEXT, wage REAL, wage_cur TEXT,
        sons INT, daughters INT, wives INT, mother INT, father INT, dependents INT)''');
      await d.execute('CREATE TABLE att(pid INT, day TEXT, present INT, PRIMARY KEY(pid, day))');
    });
    return _db!;
  }

  static Future<List<Person>> people(String status) async {
    final d = await db;
    final r = await d.query('people', where: 'status=?', whereArgs: [status], orderBy: 'name');
    return r.map(Person.fromMap).toList();
  }
  static Future<void> save(Person x) async {
    final d = await db;
    if (x.id == null) {
      final m = x.toMap()..remove('id');
      await d.insert('people', m);
    } else {
      await d.update('people', x.toMap(), where: 'id=?', whereArgs: [x.id]);
    }
  }
  static Future<void> delete(int id) async {
    final d = await db;
    await d.delete('people', where: 'id=?', whereArgs: [id]);
    await d.delete('att', where: 'pid=?', whereArgs: [id]);
  }
  static Future<void> setStatus(List<int> ids, String s) async {
    final d = await db;
    for (final i in ids) {
      await d.update('people', {'status': s}, where: 'id=?', whereArgs: [i]);
    }
  }
  static Future<void> setAtt(int pid, String day, int present) async {
    final d = await db;
    await d.insert('att', {'pid': pid, 'day': day, 'present': present}, conflictAlgorithm: ConflictAlgorithm.replace);
  }
  static Future<void> clearAtt(int pid, String day) async {
    final d = await db;
    await d.delete('att', where: 'pid=? AND day=?', whereArgs: [pid, day]);
  }
  // يعيد خريطة اليوم -> 1 حاضر / 0 غائب
  static Future<Map<String, int>> att(int pid, String from, String to) async {
    final d = await db;
    final r = await d.query('att', where: 'pid=? AND day>=? AND day<=?', whereArgs: [pid, from, to]);
    return {for (final x in r) x['day'] as String: x['present'] as int};
  }
}
