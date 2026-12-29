import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Data layer for Hisaab Kitaab.
///
/// The JSON shape is intentionally identical to the previous (v6.0) app so
/// that backups move between versions and an in-place update keeps every
/// record:
/// {
///   "tx": [{"id":..,"type":"income|expense|saving|deduction","amount":..,
///           "title":..,"category":..,"date":"yyyy-MM-dd","method":..,
///           "place":..,"note":..,"reason":..}],
///   "profile": {"name":..,"role":..,"mobile":..,"email":..,"members":..,
///               "city":..,"photo":"data:image/jpeg;base64,..."},
///   "settings": {"budget":..,"income":..,"currency":"Rs.","dark":false,
///                "notify":true,"goal":..,"dateFmt":"dmy","weekStart":"sunday",
///                "calAmt":true,"delConfirm":true,"hideAmt":false},
///   "notified": {}, "lastMonth": "yyyy-MM", "onboarded": true
/// }

/// Single source of truth for the version shown in Settings / About.
/// Keep in step with pubspec.yaml.
const kAppVersion = '7.2.0';

const kTypes = ['expense', 'income', 'saving', 'deduction'];

const kCategories = <String, List<List<String>>>{
  'expense': [
    ['🛒', 'Groceries'],
    ['🥦', 'Vegetables & Fruit'],
    ['🥛', 'Milk & Dairy'],
    ['🍞', 'Food & Bakery'],
    ['🥩', 'Meat & Fish'],
    ['🍔', 'Eating Out'],
    ['🍽️', 'Dining Out'],
    ['☕', 'Tea & Snacks'],
    ['🏠', 'House Rent'],
    ['💡', 'Electricity Bill'],
    ['🔥', 'Gas Bill'],
    ['💧', 'Water Bill'],
    ['🌐', 'Internet Bill'],
    ['📱', 'Mobile & Internet'],
    ['📲', 'Mobile Recharge'],
    ['📺', 'Cable & TV'],
    ['🧹', 'Cleaning'],
    ['🧺', 'Household Items'],
    ['🛋️', 'Furniture'],
    ['🔌', 'Appliances'],
    ['🛠️', 'Home Maintenance'],
    ['🔧', 'Repair & Maintenance'],
    ['⛽', 'Fuel & Transport'],
    ['⛽', 'Fuel'],
    ['🚌', 'Transport'],
    ['🚗', 'Vehicle Maintenance'],
    ['🧾', 'Vehicle Documents'],
    ['✈️', 'Travel'],
    ['💊', 'Medicine & Health'],
    ['🩺', 'Medical'],
    ['💊', 'Pharmacy'],
    ['🏥', 'Hospital'],
    ['📚', 'Education'],
    ['🎓', 'School Fees'],
    ['✏️', 'Books & Stationery'],
    ['👕', 'Shopping'],
    ['👔', 'Clothing'],
    ['👟', 'Shoes'],
    ['🧴', 'Personal Care'],
    ['💇', 'Salon & Grooming'],
    ['👶', 'Children'],
    ['🎬', 'Entertainment'],
    ['🎮', 'Games & Subscriptions'],
    ['🎁', 'Gifts'],
    ['👥', 'Guests'],
    ['🤲', 'Charity'],
    ['🕌', 'Zakat'],
    ['💳', 'Loan Payment'],
    ['🧾', 'Installment'],
    ['🤝', 'Committee'],
    ['🛡️', 'Insurance'],
    ['🏦', 'Bank Charges'],
    ['📄', 'Documents & Fees'],
    ['❓', 'Other Expense'],
    ['❓', 'Other'],
  ],
  'income': [
    ['💼', 'Salary'],
    ['🏪', 'Business'],
    ['💻', 'Freelance'],
    ['👨‍👩‍👧', 'From Family'],
    ['🎁', 'Extra Money Received'],
    ['💵', 'Extra Money'],
    ['🎁', 'Gift Received'],
    ['🤲', 'Committee Payout'],
    ['🏠', 'Rent Received'],
    ['💳', 'Loan Received'],
    ['↩️', 'Refund'],
    ['📈', 'Profit / Investment Return'],
    ['🎉', 'Bonus'],
    ['💰', 'Other Income'],
  ],
  'saving': [
    ['🏦', 'Bank Saving'],
    ['🤲', 'Committee Saving'],
    ['🐷', 'Cash Saving at Home'],
    ['📱', 'Mobile Wallet Saving'],
    ['📈', 'Investment'],
    ['💰', 'Other Saving'],
  ],
  'deduction': [
    ['✂️', 'Deduction'],
    ['↩️', 'Refund / Return'],
    ['➖', 'Other Deduction'],
  ],
};

const kMethods = <String, List<String>>{
  'expense': [
    'Cash',
    'Debit Card',
    'Credit Card',
    'Mobile Wallet',
    'Bank Transfer',
    'Online Payment',
  ],
  'income': ['Cash', 'Bank Transfer', 'Mobile Wallet', 'Cheque', 'Online'],
  'saving': [
    'Bank Account',
    'Committee',
    'Cash at Home',
    'Mobile Wallet',
    'Other',
  ],
  'deduction': ['Cash', 'Bank Account', 'Mobile Wallet', 'Other'],
};

const kMethodLabel = <String, String>{
  'expense': 'Paid Via',
  'income': 'Received Via',
  'saving': 'Where is this saving kept?',
  'deduction': 'Deducted From',
};

const kPlaceLabel = <String, String>{
  'saving': 'Bank / Committee Name (optional)',
  'income': 'Received From (optional)',
};

String typeLabel(String t) =>
    const {
      'expense': 'Expense',
      'income': 'Income',
      'saving': 'Saving',
      'deduction': 'Deduction',
    }[t] ??
    t;

String categoryIcon(String cat) {
  for (final list in kCategories.values) {
    for (final c in list) {
      if (c[1] == cat) return c[0];
    }
  }
  return '•';
}

/// Tolerant numeric parsing: backups from older versions (or hand-edited
/// files) may carry numbers as strings; never let that reject a backup.
double asDouble(Object? v) => v is num
    ? v.toDouble()
    : (double.tryParse('${v ?? ''}'.replaceAll(',', '').trim()) ?? 0);

int asInt(Object? v) =>
    v is num ? v.toInt() : (int.tryParse('${v ?? ''}'.trim()) ?? 0);

/// Parse a user-typed amount, accepting grouping commas and spaces
/// (e.g. "1,500" or "85 000").
double? parseAmount(String raw) =>
    double.tryParse(raw.replaceAll(',', '').replaceAll(' ', '').trim());

class TxEntry {
  TxEntry({
    required this.id,
    required this.type,
    required this.amount,
    required this.title,
    required this.category,
    required this.date,
    this.method = '',
    this.place = '',
    this.note = '',
    this.reason = '',
  });

  int id;
  String type;
  double amount;
  String title;
  String category;
  String date; // yyyy-MM-dd
  String method;
  String place;
  String note;
  String reason;

  factory TxEntry.fromJson(Map<String, dynamic> j) => TxEntry(
    id: asInt(j['id']),
    type: kTypes.contains(j['type']) ? j['type'].toString() : 'expense',
    amount: asDouble(j['amount']),
    title: (j['title'] ?? '').toString(),
    category: (j['category'] ?? '').toString(),
    date: (j['date'] ?? '').toString(),
    method: (j['method'] ?? '').toString(),
    place: (j['place'] ?? '').toString(),
    note: (j['note'] ?? '').toString(),
    reason: (j['reason'] ?? '').toString(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type,
    'amount': amount == amount.roundToDouble() ? amount.toInt() : amount,
    'title': title,
    'category': category,
    'date': date,
    'method': method,
    'place': place,
    'note': note,
    'reason': reason,
  };

  String get month => date.length >= 7 ? date.substring(0, 7) : '';

  /// Item detail is optional: fall back to the category name for display.
  String get displayTitle => title.trim().isEmpty ? category : title;
}

class MonthSums {
  double income = 0, expense = 0, saving = 0, deduction = 0;
  double get balance => income - expense - saving - deduction;
  double get surplus => income - expense - deduction;
}

class AppDb {
  AppDb();

  List<TxEntry> tx = [];
  Map<String, dynamic> profile = {
    'name': '',
    'role': 'Head of Family',
    'mobile': '',
    'email': '',
    'members': '',
    'city': '',
    'photo': '',
  };
  Map<String, dynamic> settings = {
    'budget': 0,
    'income': 0,
    'currency': 'Rs.',
    'dark': false,
    'notify': true,
    'goal': 0,
    'dateFmt': 'dmy',
    'weekStart': 'sunday',
    'calAmt': true,
    'delConfirm': true,
    'hideAmt': false,
  };
  Map<String, dynamic> notified = {};
  String lastMonth = '';
  bool onboarded = false;

  /// Parse the exact JSON format used by the previous app / its backups.
  /// Returns null when the payload is not a recognisable backup.
  static AppDb? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final j = decoded.cast<String, dynamic>();
      if (j['tx'] is! List) return null;
      final db = AppDb();
      db.tx = (j['tx'] as List)
          .whereType<Map>()
          .map((e) => TxEntry.fromJson(e.cast<String, dynamic>()))
          .toList();
      // Guarantee unique ids so edit/delete always hit exactly one record,
      // even if an old backup contains duplicates.
      final seen = <int>{};
      var nextId = db.tx.fold(0, (m, t) => t.id > m ? t.id : m) + 1;
      for (final t in db.tx) {
        if (t.id == 0 || !seen.add(t.id)) {
          t.id = nextId++;
          seen.add(t.id);
        }
      }
      if (j['profile'] is Map) {
        db.profile.addAll((j['profile'] as Map).cast<String, dynamic>());
      }
      if (j['settings'] is Map) {
        db.settings.addAll((j['settings'] as Map).cast<String, dynamic>());
      }
      if (j['notified'] is Map) {
        db.notified = (j['notified'] as Map).cast<String, dynamic>();
      }
      db.lastMonth = (j['lastMonth'] ?? '').toString();
      db.onboarded = j['onboarded'] == true;
      return db;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toJson() => {
    'tx': tx.map((t) => t.toJson()).toList(),
    'profile': profile,
    'settings': settings,
    'notified': notified,
    'lastMonth': lastMonth,
    'onboarded': onboarded,
  };

  String encode() => jsonEncode(toJson());

  // --- convenience accessors ---
  String get currency => (settings['currency'] ?? 'Rs.').toString();
  bool get hideAmounts => settings['hideAmt'] == true;
  bool get notifyEnabled => settings['notify'] != false;
  bool get calendarAmounts => settings['calAmt'] != false;
  bool get confirmDelete => settings['delConfirm'] != false;
  String get dateFormat => (settings['dateFmt'] ?? 'dmy').toString();
  String get weekStart => (settings['weekStart'] ?? 'sunday').toString();
  double get savingsGoal => asDouble(settings['goal']);
  String get profileName => (profile['name'] ?? '').toString();

  List<TxEntry> txOf(String month) =>
      tx.where((t) => t.month == month).toList();

  MonthSums sums(String month) {
    final s = MonthSums();
    for (final t in txOf(month)) {
      switch (t.type) {
        case 'income':
          s.income += t.amount;
        case 'expense':
          s.expense += t.amount;
        case 'saving':
          s.saving += t.amount;
        case 'deduction':
          s.deduction += t.amount;
      }
    }
    return s;
  }

  /// Expense + deduction totals per category, largest first.
  List<MapEntry<String, double>> categoryTotals(String month) {
    final map = <String, double>{};
    for (final t in txOf(month)) {
      if (t.type == 'expense' || t.type == 'deduction') {
        map[t.category] = (map[t.category] ?? 0) + t.amount;
      }
    }
    final list = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return list;
  }

  List<String> allMonths(String viewMonth) {
    final set = <String>{monthKey(DateTime.now()), viewMonth};
    for (final t in tx) {
      if (t.month.isNotEmpty) set.add(t.month);
    }
    return set.toList()..sort((a, b) => b.compareTo(a));
  }
}

// ---------------------------------------------------------------------------
// Formatting helpers (en-IN digit grouping, same as the previous app)
// ---------------------------------------------------------------------------

String groupIndian(num value) {
  final neg = value < 0;
  // Round to paise first so values like 999.999 carry into the whole part.
  final cents = (value.abs() * 100).round();
  final whole = cents ~/ 100;
  var frac = '';
  final rem = cents % 100;
  if (rem != 0) {
    frac = '.${rem.toString().padLeft(2, '0')}'.replaceFirst(
      RegExp(r'0+$'),
      '',
    );
  }
  final s = whole.toString();
  String grouped;
  if (s.length <= 3) {
    grouped = s;
  } else {
    final tail = s.substring(s.length - 3);
    var head = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (head.length > 2) {
      parts.insert(0, head.substring(head.length - 2));
      head = head.substring(0, head.length - 2);
    }
    if (head.isNotEmpty) parts.insert(0, head);
    grouped = '${parts.join(',')},$tail';
  }
  return '${neg ? '-' : ''}$grouped$frac';
}

String monthKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}';

String dateKey(DateTime d) =>
    '${monthKey(d)}-${d.day.toString().padLeft(2, '0')}';

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _monthShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String monthLabel(String mk) {
  final p = mk.split('-');
  if (p.length != 2) return mk;
  final m = int.tryParse(p[1]) ?? 1;
  return '${_monthNames[(m - 1).clamp(0, 11)]} ${p[0]}';
}

String formatDate(String ds, String fmt) {
  if (ds.isEmpty) return '';
  if (fmt == 'ymd') return ds;
  final p = ds.split('-').map(int.tryParse).toList();
  if (p.length != 3 || p.contains(null)) return ds;
  final mon = _monthShort[(p[1]! - 1).clamp(0, 11)];
  if (fmt == 'mdy') return '$mon ${p[2]}, ${p[0]}';
  return '${p[2].toString().padLeft(2, '0')} $mon ${p[0]}';
}

String shortNum(num n) {
  final a = n.abs();
  if (a >= 1000000) {
    final v = n / 1000000;
    return '${v == v.roundToDouble() ? v.toInt() : v.toStringAsFixed(1)}M';
  }
  if (a >= 10000) return '${(n / 1000).round()}k';
  if (a >= 1000) {
    final v = n / 1000;
    return '${v == v.roundToDouble() ? v.toInt() : v.toStringAsFixed(1)}k';
  }
  return n == n.roundToDouble() ? n.toInt().toString() : n.toString();
}

// ---------------------------------------------------------------------------
// Native bridge (Android): legacy data migration, Downloads, share, notify
// ---------------------------------------------------------------------------

class NativeBridge {
  static const _channel = MethodChannel('hisaab_kitaab/native');

  /// Old app mirror: SharedPreferences "hisaabkitaab" keys hk_db/hk_onboarded.
  static Future<Map<String, String?>> legacyData() async {
    try {
      final r = await _channel.invokeMapMethod<String, dynamic>('getLegacy');
      return {
        'hk_db': r?['hk_db']?.toString(),
        'hk_onboarded': r?['hk_onboarded']?.toString(),
      };
    } catch (_) {
      return {'hk_db': null, 'hk_onboarded': null};
    }
  }

  /// Keep the legacy mirror updated so the record format never diverges.
  static Future<void> saveLegacy(String json, bool onboarded) async {
    try {
      await _channel.invokeMethod('saveLegacy', {
        'hk_db': json,
        'hk_onboarded': onboarded ? '1' : '0',
      });
    } catch (_) {}
  }

  static Future<bool> saveToDownloads(
    String name,
    Uint8List bytes,
    String mime,
  ) async {
    try {
      final ok = await _channel.invokeMethod<bool>('saveDownload', {
        'name': name,
        'bytes': bytes,
        'mime': mime,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> shareFile(
    String name,
    Uint8List bytes,
    String mime,
  ) async {
    try {
      final ok = await _channel.invokeMethod<bool>('shareFile', {
        'name': name,
        'bytes': bytes,
        'mime': mime,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> notify(String title, String text) async {
    try {
      await _channel.invokeMethod('notify', {'title': title, 'text': text});
    } catch (_) {}
  }

  /// Ask for the Android 13+ notification permission ahead of time (e.g.
  /// when the user turns the month-end summary on in Settings), so the
  /// first real notification is not lost behind the permission dialog.
  static Future<void> requestNotifyPermission() async {
    try {
      await _channel.invokeMethod('requestNotify');
    } catch (_) {}
  }
}

// ---------------------------------------------------------------------------
// Store: load (with one-time migration from the previous app), save
// ---------------------------------------------------------------------------

class DbStore {
  static const _key = 'hk_flutter_db_v1';

  /// True when records were carried over from the previous app on this load.
  bool migratedFromLegacy = false;

  Future<AppDb> load() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = AppDb.tryParse(prefs.getString(_key));
    if (existing != null) return existing;

    // First launch of the Flutter build. If the previous app left its
    // mirror behind (update install), import it wholesale.
    final legacy = await NativeBridge.legacyData();
    final migrated = AppDb.tryParse(legacy['hk_db']);
    if (migrated != null) {
      if (legacy['hk_onboarded'] == '1') migrated.onboarded = true;
      migratedFromLegacy = true;
      await save(migrated);
      return migrated;
    }
    return AppDb();
  }

  Future<void> save(AppDb db) async {
    final json = db.encode();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, json);
    await NativeBridge.saveLegacy(json, db.onboarded);
  }

  Future<void> clear(AppDb db) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    await save(db);
  }
}
