import 'dart:convert';
import 'dart:typed_data';

import 'data.dart';

/// Export builders. Formats match the previous app:
/// - CSV / Excel columns: Date, Type, Title, Category, Amount, Method,
///   Place, Reason, Note (all records, sorted by date for Excel).
/// - PDF: monthly statement with totals, entry lines and the developer
///   credit in the footer.
/// - JSON backup: the full database object, unchanged.

String _csvCell(Object? v) => '"${(v ?? '').toString().replaceAll('"', '""')}"';

List<List<Object?>> _rows(AppDb db, {required bool sorted}) {
  final list = [...db.tx];
  if (sorted) {
    list.sort((a, b) {
      final c = a.date.compareTo(b.date);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
  }
  return [
    [
      'Date',
      'Type',
      'Title',
      'Category',
      'Amount',
      'Method',
      'Place',
      'Reason',
      'Note',
    ],
    ...list.map(
      (t) => [
        t.date,
        typeLabel(t.type),
        t.displayTitle,
        t.category,
        t.amount == t.amount.roundToDouble() ? t.amount.toInt() : t.amount,
        t.method,
        t.place,
        t.reason,
        t.note,
      ],
    ),
  ];
}

String buildCsv(AppDb db) =>
    // UTF-8 BOM so Excel shows non-English titles correctly.
    '\uFEFF${_rows(db, sorted: false).map((r) => r.map(_csvCell).join(',')).join('\n')}';

String buildBackupJson(AppDb db) =>
    const JsonEncoder.withIndent('  ').convert(db.toJson());

String _money(AppDb db, num n) => '${db.currency} ${groupIndian(n)}';

String _sign(String type) =>
    type == 'income' ? '+' : (type == 'saving' ? '->' : '-');

List<String> statementLines(AppDb db, String month) {
  final s = db.sums(month);
  final rows = db.txOf(month)
    ..sort((a, b) {
      final c = a.date.compareTo(b.date);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
  String pad(String v, int n) =>
      v.length >= n ? v.substring(0, n) : v.padRight(n);
  final lines = <String>[
    'Statement for ${monthLabel(month)}',
    'Generated: ${formatDate(dateKey(DateTime.now()), db.dateFormat)}',
    'Account: ${db.profileName.isEmpty ? '-' : db.profileName}',
    '',
    'Total Income:    ${_money(db, s.income)}',
    'Total Expenses:  ${_money(db, s.expense)}',
    'Deductions:      ${_money(db, s.deduction)}',
    'Savings:         ${_money(db, s.saving)}',
    'Balance:         ${_money(db, s.balance)}',
    '',
    'Date       Type       Item                     Category            Amount',
    '-' * 74,
  ];
  if (rows.isEmpty) {
    lines.add('No records in this month.');
  } else {
    for (final t in rows) {
      lines.add(
        '${pad(t.date, 11)}${pad(typeLabel(t.type), 11)}'
        '${pad(t.displayTitle, 25)}${pad(t.category, 20)}'
        '${_sign(t.type)} ${_money(db, t.amount)}',
      );
    }
  }
  lines.add('');
  lines.add('Developed by Muhammad Saad Jadoon');
  return lines;
}

// ---------------------------------------------------------------------------
// Minimal XLSX writer (stored ZIP + inline strings), no external packages.
// ---------------------------------------------------------------------------

final _crcTable = () {
  final table = List<int>.filled(256, 0);
  for (var n = 0; n < 256; n++) {
    var c = n;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
    table[n] = c;
  }
  return table;
}();

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final b in bytes) {
    crc = _crcTable[(crc ^ b) & 0xFF] ^ (crc >> 8);
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

Uint8List _zipStored(Map<String, List<int>> files) {
  final out = BytesBuilder();
  final central = BytesBuilder();
  void u16(BytesBuilder b, int v) {
    b.addByte(v & 0xFF);
    b.addByte((v >> 8) & 0xFF);
  }

  void u32(BytesBuilder b, int v) {
    for (var i = 0; i < 4; i++) {
      b.addByte((v >> (8 * i)) & 0xFF);
    }
  }

  var offset = 0;
  files.forEach((name, data) {
    final nameBytes = utf8.encode(name);
    final crc = _crc32(data);
    final local = BytesBuilder();
    u32(local, 0x04034b50);
    u16(local, 20);
    u16(local, 0x0800); // UTF-8 names
    u16(local, 0); // stored
    u16(local, 0);
    u16(local, 0x21); // 1980-01-01
    u32(local, crc);
    u32(local, data.length);
    u32(local, data.length);
    u16(local, nameBytes.length);
    u16(local, 0);
    local.add(nameBytes);
    local.add(data);
    final localBytes = local.toBytes();
    out.add(localBytes);

    u32(central, 0x02014b50);
    u16(central, 20);
    u16(central, 20);
    u16(central, 0x0800);
    u16(central, 0);
    u16(central, 0);
    u16(central, 0x21);
    u32(central, crc);
    u32(central, data.length);
    u32(central, data.length);
    u16(central, nameBytes.length);
    u16(central, 0);
    u16(central, 0);
    u16(central, 0);
    u16(central, 0);
    u32(central, 0);
    u32(central, offset);
    central.add(nameBytes);
    offset += localBytes.length;
  });
  final centralBytes = central.toBytes();
  out.add(centralBytes);
  final end = BytesBuilder();
  u32(end, 0x06054b50);
  u16(end, 0);
  u16(end, 0);
  u16(end, files.length);
  u16(end, files.length);
  u32(end, centralBytes.length);
  u32(end, offset);
  u16(end, 0);
  out.add(end.toBytes());
  return out.toBytes();
}

String _xmlEsc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _colName(int i) {
  var name = '';
  var n = i;
  do {
    name = String.fromCharCode(65 + (n % 26)) + name;
    n = n ~/ 26 - 1;
  } while (n >= 0);
  return name;
}

Uint8List buildXlsx(AppDb db) {
  final rows = _rows(db, sorted: true);
  final sheet = StringBuffer(
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
    '<cols>'
    '<col min="1" max="1" width="13"/><col min="2" max="2" width="12"/>'
    '<col min="3" max="3" width="28"/><col min="4" max="4" width="22"/>'
    '<col min="5" max="5" width="14"/><col min="6" max="6" width="16"/>'
    '<col min="7" max="7" width="18"/><col min="8" max="8" width="20"/>'
    '<col min="9" max="9" width="24"/></cols><sheetData>',
  );
  for (var r = 0; r < rows.length; r++) {
    sheet.write('<row r="${r + 1}">');
    for (var c = 0; c < rows[r].length; c++) {
      final v = rows[r][c];
      final ref = '${_colName(c)}${r + 1}';
      if (v is num) {
        sheet.write('<c r="$ref"><v>$v</v></c>');
      } else {
        sheet.write(
          '<c r="$ref" t="inlineStr"><is><t xml:space="preserve">${_xmlEsc(v.toString())}</t></is></c>',
        );
      }
    }
    sheet.write('</row>');
  }
  sheet.write('</sheetData></worksheet>');

  return _zipStored({
    '[Content_Types].xml': utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '</Types>',
    ),
    '_rels/.rels': utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>',
    ),
    'xl/workbook.xml': utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets><sheet name="Hisaab Kitaab" sheetId="1" r:id="rId1"/></sheets></workbook>',
    ),
    'xl/_rels/workbook.xml.rels': utf8.encode(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
      '</Relationships>',
    ),
    'xl/worksheets/sheet1.xml': utf8.encode(sheet.toString()),
  });
}

// ---------------------------------------------------------------------------
// Minimal PDF writer (A4, Helvetica / Courier), no external packages.
// ---------------------------------------------------------------------------

String _pdfEsc(String s) {
  final clean = s.replaceAll(RegExp(r'[^\x20-\x7E]'), '?');
  return clean
      .replaceAll('\\', r'\\')
      .replaceAll('(', r'\(')
      .replaceAll(')', r'\)');
}

Uint8List buildPdf(AppDb db, String month) {
  final lines = statementLines(db, month);
  const linesPerPage = 46;
  final pages = <List<String>>[];
  for (var i = 0; i < lines.length; i += linesPerPage) {
    pages.add(
      lines.sublist(
        i,
        i + linesPerPage > lines.length ? lines.length : i + linesPerPage,
      ),
    );
  }
  if (pages.isEmpty) pages.add(const []);

  // Object layout: 1 catalog, 2 pages, 3 font bold, 4 font mono,
  // then per page: page object + content object.
  final objects = <int, String>{};
  final pageIds = <int>[];
  var nextId = 5;
  for (var p = 0; p < pages.length; p++) {
    final pageId = nextId++;
    final contentId = nextId++;
    pageIds.add(pageId);
    final content = StringBuffer();
    if (p == 0) {
      content.write(
        'BT /F1 17 Tf 42 792 Td (${_pdfEsc('Hisaab Kitaab - Monthly Statement')}) Tj ET\n',
      );
    }
    content.write('BT /F2 9.5 Tf 42 ${p == 0 ? 756 : 792} Td 13 TL\n');
    for (final line in pages[p]) {
      final clipped = line.length > 96 ? line.substring(0, 96) : line;
      content.write('(${_pdfEsc(clipped)}) Tj T*\n');
    }
    content.write('ET');
    final stream = content.toString();
    objects[pageId] =
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> '
        '/Contents $contentId 0 R >>';
    objects[contentId] =
        '<< /Length ${stream.length} >>\nstream\n$stream\nendstream';
  }
  objects[1] = '<< /Type /Catalog /Pages 2 0 R >>';
  objects[2] =
      '<< /Type /Pages /Kids [${pageIds.map((i) => '$i 0 R').join(' ')}] '
      '/Count ${pageIds.length} >>';
  objects[3] = '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>';
  objects[4] = '<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>';

  final out = BytesBuilder();
  final offsets = <int, int>{};
  void write(String s) => out.add(latin1.encode(s));
  write('%PDF-1.4\n');
  final maxId = objects.keys.reduce((a, b) => a > b ? a : b);
  for (var id = 1; id <= maxId; id++) {
    offsets[id] = out.length;
    write('$id 0 obj\n${objects[id]}\nendobj\n');
  }
  final xrefPos = out.length;
  write('xref\n0 ${maxId + 1}\n0000000000 65535 f \n');
  for (var id = 1; id <= maxId; id++) {
    write('${offsets[id].toString().padLeft(10, '0')} 00000 n \n');
  }
  write(
    'trailer\n<< /Size ${maxId + 1} /Root 1 0 R >>\n'
    'startxref\n$xrefPos\n%%EOF',
  );
  return out.toBytes();
}
