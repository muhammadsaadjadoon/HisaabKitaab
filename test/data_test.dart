import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/data.dart';
import 'package:hisaab_kitaab/exports.dart';

void main() {
  // A backup in the exact shape the previous (v6.0) app exported.
  const oldBackup = '''
{
  "tx": [
    {"id": 1735689600000, "type": "income", "amount": 50000,
     "title": "Monthly income", "category": "Salary", "date": "2026-01-01",
     "method": "Bank Transfer", "place": "", "note": "", "reason": ""},
    {"id": 1735689600001, "type": "expense", "amount": 4200.5,
     "title": "Groceries", "category": "Groceries", "date": "2026-01-03",
     "method": "Cash", "place": "", "note": "Weekly", "reason": ""},
    {"id": 1735689600002, "type": "saving", "amount": 6000,
     "title": "Bank saving", "category": "Bank Saving", "date": "2026-01-10",
     "method": "Bank Account", "place": "My Bank", "note": "", "reason": ""},
    {"id": 1735689600003, "type": "deduction", "amount": 500,
     "title": "Advance cut", "category": "Deduction", "date": "2026-01-12",
     "method": "Cash", "place": "", "note": "", "reason": "Advance taken"}
  ],
  "profile": {"name": "Test User", "role": "Head of Family",
              "mobile": "", "email": "", "members": "5", "city": "Haripur",
              "photo": ""},
  "settings": {"budget": 0, "income": 0, "currency": "Rs.", "dark": false,
               "notify": true, "goal": 100000, "dateFmt": "dmy",
               "weekStart": "monday", "calAmt": true, "delConfirm": true,
               "hideAmt": false},
  "notified": {"2025-12": true},
  "lastMonth": "2026-01",
  "onboarded": true
}
''';

  test('old-format backup parses with every field intact', () {
    final db = AppDb.tryParse(oldBackup);
    expect(db, isNotNull);
    expect(db!.tx.length, 4);
    expect(db.onboarded, isTrue);
    expect(db.profileName, 'Test User');
    expect(db.weekStart, 'monday');
    expect(db.savingsGoal, 100000);
    expect(db.tx[3].reason, 'Advance taken');

    final s = db.sums('2026-01');
    expect(s.income, 50000);
    expect(s.expense, 4200.5);
    expect(s.saving, 6000);
    expect(s.deduction, 500);
    expect(s.balance, 50000 - 4200.5 - 6000 - 500);
  });

  test('export round-trips back to the same records', () {
    final db = AppDb.tryParse(oldBackup)!;
    final again = AppDb.tryParse(buildBackupJson(db));
    expect(again, isNotNull);
    expect(again!.tx.length, db.tx.length);
    expect(again.tx.map((t) => t.id), db.tx.map((t) => t.id));
    expect(again.tx.map((t) => t.amount), db.tx.map((t) => t.amount));
    expect(again.profile, db.profile);
    expect(jsonDecode(buildBackupJson(db))['tx'], hasLength(4));
  });

  test('invalid payloads are rejected, empty db is clean', () {
    expect(AppDb.tryParse(null), isNull);
    expect(AppDb.tryParse(''), isNull);
    expect(AppDb.tryParse('not json'), isNull);
    expect(AppDb.tryParse('{"hello": 1}'), isNull);
    final fresh = AppDb();
    expect(fresh.tx, isEmpty);
    expect(fresh.onboarded, isFalse);
  });

  test('csv, xlsx and pdf exports are well formed', () {
    final db = AppDb.tryParse(oldBackup)!;
    final csv = buildCsv(db);
    expect(
      csv.split('\n').first,
      '\uFEFF"Date","Type","Title","Category","Amount","Method","Place","Reason","Note"',
    );
    expect(csv, contains('"Monthly income"'));

    final xlsx = buildXlsx(db);
    expect(xlsx.sublist(0, 2), [0x50, 0x4B]); // PK zip signature
    expect(
      utf8.decode(xlsx, allowMalformed: true),
      contains('xl/worksheets/sheet1.xml'),
    );

    final pdf = buildPdf(db, '2026-01');
    final text = String.fromCharCodes(pdf);
    expect(text.startsWith('%PDF-1.4'), isTrue);
    expect(text, contains('Hisaab Kitaab - Monthly Statement'));
    expect(text, contains('Developed by Muhammad Saad Jadoon'));
    expect(text.trimRight().endsWith('%%EOF'), isTrue);
  });

  test('indian digit grouping matches the previous app', () {
    expect(groupIndian(85000), '85,000');
    expect(groupIndian(1234567), '12,34,567');
    expect(groupIndian(2500), '2,500');
    expect(groupIndian(4200.5), '4,200.5');
  });

  test('amount parsing accepts grouped numbers', () {
    expect(parseAmount('1,500'), 1500);
    expect(parseAmount('85 000'), 85000);
    expect(parseAmount('4200.50'), 4200.5);
    expect(parseAmount(''), isNull);
    expect(parseAmount('abc'), isNull);
  });

  test('digit grouping rounds paise with carry', () {
    expect(groupIndian(999.999), '1,000');
    expect(groupIndian(4200.567), '4,200.57');
    expect(groupIndian(4200.05), '4,200.05');
    expect(groupIndian(-2500), '-2,500');
    expect(shortNum(999999), '1000k');
    expect(shortNum(1500000), '1.5M');
    expect(shortNum(8500), '8.5k');
  });

  test('string numbers and duplicate ids in a backup are repaired', () {
    final db = AppDb.tryParse('''
{"tx":[
 {"id":7,"type":"expense","amount":"1500","title":"A","category":"Gas Bill","date":"2026-01-05"},
 {"id":7,"type":"weird","amount":200,"title":"B","category":"Other","date":"2026-01-06"}
],
 "profile":{"name":"T"},"settings":{"goal":"100000"},"onboarded":true}
''');
    expect(db, isNotNull);
    expect(db!.tx[0].amount, 1500);
    expect(db.tx[1].type, 'expense'); // unknown type normalised
    expect(db.tx[0].id, isNot(db.tx[1].id)); // ids made unique
    expect(db.savingsGoal, 100000);
  });

  test('entry with empty item detail round-trips and shows category', () {
    final entry = TxEntry(
      id: 42,
      type: 'expense',
      amount: 1500,
      title: '',
      category: 'Gas Bill',
      date: '2026-01-05',
      method: 'Cash',
    );
    expect(entry.displayTitle, 'Gas Bill');

    final db = AppDb()..tx = [entry];
    final again = AppDb.tryParse(buildBackupJson(db));
    expect(again, isNotNull);
    expect(again!.tx.single.title, '');
    expect(again.tx.single.displayTitle, 'Gas Bill');
    expect(buildCsv(db), contains('"Gas Bill","Gas Bill"'));
    expect(statementLines(db, '2026-01').join('\n'), contains('Gas Bill'));
  });
}
