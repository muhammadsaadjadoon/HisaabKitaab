import 'dart:convert';

import 'package:flutter/material.dart';

import 'data.dart';

/// Decode a stored profile photo ("data:image/...;base64,...") safely.
/// Returns null for empty/corrupt data instead of throwing while building.
ImageProvider? profilePhotoImage(String photo) {
  if (!photo.startsWith('data:')) return null;
  try {
    return MemoryImage(base64Decode(photo.substring(photo.indexOf(',') + 1)));
  } catch (_) {
    return null;
  }
}

/// Avatar initial for a name, falling back to the app's own initial.
String initialLetter(String name) =>
    name.trim().isEmpty ? 'H' : name.trim()[0].toUpperCase();

/// Design system: deep-green identity carried through every screen.
abstract final class HK {
  static const deep = Color(0xFF07392B);
  static const primary = Color(0xFF0B6B4F);
  static const accent = Color(0xFF0E9F6E);
  static const accentSoft = Color(0xFFDFF3EA);
  static const bg = Color(0xFFF3F7F5);
  static const ink = Color(0xFF10231C);
  static const muted = Color(0xFF647A6F);
  static const mutedDark = Color(0xFF9DB4A9);
  static const lineDark = Color(0xFF22382E);
  static const softDark = Color(0xFF173B2E);
  static const line = Color(0xFFE2ECE7);
  static const red = Color(0xFFD64545);
  static const amber = Color(0xFFE9A13B);
  static const teal = Color(0xFF0E8A8A);
  static const blue = Color(0xFF29548A);

  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0A4A37), deep, Color(0xFF052A20)],
  );

  static const chartColors = [
    Color(0xFF0E9F6E),
    Color(0xFFD64545),
    Color(0xFFE9A13B),
    Color(0xFF29548A),
    Color(0xFF0E8A8A),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFF65A30D),
    Color(0xFFEA580C),
    Color(0xFF0891B2),
    Color(0xFF475569),
    Color(0xFFB7791F),
  ];

  static Color typeColor(String type) => switch (type) {
    'income' => accent,
    'expense' => red,
    'saving' => teal,
    _ => amber,
  };

  static String typeSign(String type) =>
      type == 'income' ? '+' : (type == 'saving' ? '➜' : '−');
}

ThemeData hkTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: HK.primary,
        brightness: brightness,
      ).copyWith(
        primary: HK.primary,
        onPrimary: Colors.white,
        secondary: HK.accent,
        surface: dark ? const Color(0xFF122019) : Colors.white,
        onSurface: dark ? const Color(0xFFE7F2EC) : HK.ink,
        error: HK.red,
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? const Color(0xFF0B1712) : HK.bg,
    fontFamily: 'Roboto',
    textTheme: const TextTheme(
      headlineSmall: TextStyle(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
      ),
      titleLarge: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.2),
      titleMedium: TextStyle(fontWeight: FontWeight.w700),
      titleSmall: TextStyle(fontWeight: FontWeight.w700),
      bodyMedium: TextStyle(height: 1.35),
      bodySmall: TextStyle(height: 1.35),
      labelLarge: TextStyle(fontWeight: FontWeight.w700),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: dark ? const Color(0xFF22382E) : HK.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF16261E) : const Color(0xFFF7FAF8),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: dark ? const Color(0xFF2A4538) : HK.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: dark ? const Color(0xFF2A4538) : HK.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: HK.primary, width: 1.6),
      ),
      labelStyle: const TextStyle(fontWeight: FontWeight.w600),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: HK.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: HK.primary,
        minimumSize: const Size.fromHeight(48),
        side: const BorderSide(color: HK.primary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      side: BorderSide(color: dark ? HK.lineDark : HK.line),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 74,
      elevation: 0,
      backgroundColor: dark ? const Color(0xFF101E17) : Colors.white,
      indicatorColor: HK.accentSoft,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w600,
          color: states.contains(WidgetState.selected)
              ? HK.deep
              : (dark ? const Color(0xFF9DB4A9) : HK.muted),
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 25,
          color: states.contains(WidgetState.selected)
              ? HK.deep
              : (dark ? const Color(0xFF9DB4A9) : HK.muted),
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: HK.deep,
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    dividerTheme: DividerThemeData(
      color: dark ? const Color(0xFF22382E) : HK.line,
      thickness: 1,
    ),
  );
}

/// App-wide controller: database, viewed month, persistence.
class AppController extends ChangeNotifier {
  AppController(this.db, this.store);

  AppDb db;
  final DbStore store;
  String viewMonth = monthKey(DateTime.now());
  String? monthBanner;

  String money(num n) => db.hideAmounts
      ? '${db.currency} ••••'
      : '${db.currency} ${groupIndian(n)}';

  String signedMoney(TxEntry t) => '${HK.typeSign(t.type)} ${money(t.amount)}';

  String fmtDate(String ds) => formatDate(ds, db.dateFormat);

  Future<void> persist() async {
    await store.save(db);
    notifyListeners();
  }

  void refresh() => notifyListeners();

  void setViewMonth(String mk) {
    viewMonth = mk;
    notifyListeners();
  }

  void shiftViewMonth(int delta) {
    final p = viewMonth.split('-').map(int.parse).toList();
    viewMonth = monthKey(DateTime(p[0], p[1] + delta, 1));
    notifyListeners();
  }

  Future<void> upsert(TxEntry entry) async {
    final i = db.tx.indexWhere((t) => t.id == entry.id);
    if (i >= 0) {
      db.tx[i] = entry;
    } else {
      db.tx.add(entry);
    }
    viewMonth = entry.month;
    await persist();
  }

  Future<void> deleteEntry(int id) async {
    db.tx.removeWhere((t) => t.id == id);
    await persist();
  }

  Future<void> replaceDb(AppDb next) async {
    db = next;
    viewMonth = monthKey(DateTime.now());
    await persist();
  }
}

/// Soft entrance: fade + gentle rise, staggered by [index].
class Rise extends StatelessWidget {
  const Rise({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + index * 70),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v.clamp(0, 1),
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - v)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.child, this.padding});
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF22382E)
              : HK.line,
        ),
        boxShadow: [
          BoxShadow(
            color: HK.deep.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: padding ?? const EdgeInsets.all(18),
      child: child,
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.title, this.subtitle, {super.key, this.icon});
  final String title;
  final String subtitle;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: dark ? HK.softDark : HK.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon ?? Icons.receipt_long_outlined,
              color: dark ? HK.accent : HK.primary,
              size: 28,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: HK.muted, fontSize: 13.5),
          ),
        ],
      ),
    );
  }
}

class KeyValueRow extends StatelessWidget {
  const KeyValueRow(this.label, this.value, {super.key, this.valueColor});
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: HK.muted, fontSize: 14),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14.5,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One record row with labelled Edit / Delete actions.
class TxRow extends StatelessWidget {
  const TxRow({
    super.key,
    required this.controller,
    required this.entry,
    required this.onEdit,
    required this.onDelete,
    this.showDate = true,
  });

  final AppController controller;
  final TxEntry entry;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final t = entry;
    final extra = [
      t.category,
      if (showDate) controller.fmtDate(t.date),
      if (t.method.isNotEmpty) t.method,
      if (t.place.isNotEmpty) t.place,
      if (t.reason.isNotEmpty) 'Reason: ${t.reason}',
      if (t.note.isNotEmpty) t.note,
    ].join(' • ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: HK.typeColor(t.type).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Text(
              categoryIcon(t.category),
              style: const TextStyle(fontSize: 21),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.displayTitle,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  extra,
                  style: const TextStyle(color: HK.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _MiniAction(
                      icon: Icons.edit_outlined,
                      label: 'Edit',
                      onTap: onEdit,
                    ),
                    const SizedBox(width: 8),
                    _MiniAction(
                      icon: Icons.delete_outline,
                      label: 'Delete',
                      danger: true,
                      onTap: onDelete,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 118),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                controller.signedMoney(t),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: HK.typeColor(t.type),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? HK.red : HK.primary;
    return Material(
      color: color.withValues(alpha: 0.09),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Entries grouped by date, newest group first, with per-day totals.
class GroupedTxList extends StatelessWidget {
  const GroupedTxList({
    super.key,
    required this.controller,
    required this.entries,
    required this.onEdit,
    required this.onDelete,
    this.ascending = false,
  });

  final AppController controller;
  final List<TxEntry> entries;
  final void Function(TxEntry) onEdit;
  final void Function(TxEntry) onDelete;
  final bool ascending;

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<TxEntry>>{};
    for (final t in entries) {
      groups.putIfAbsent(t.date, () => []).add(t);
    }
    final dates = groups.keys.toList()..sort();
    final ordered = ascending ? dates : dates.reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < ordered.length; i++) ...[
          _DateHeader(
            controller: controller,
            date: ordered[i],
            list: groups[ordered[i]]!,
          ),
          for (final t
              in (groups[ordered[i]]!..sort(
                (a, b) =>
                    ascending ? a.id.compareTo(b.id) : b.id.compareTo(a.id),
              )))
            TxRow(
              controller: controller,
              entry: t,
              showDate: false,
              onEdit: () => onEdit(t),
              onDelete: () => onDelete(t),
            ),
          if (i < ordered.length - 1) const Divider(height: 8),
        ],
      ],
    );
  }
}

class _DateHeader extends StatelessWidget {
  const _DateHeader({
    required this.controller,
    required this.date,
    required this.list,
  });
  final AppController controller;
  final String date;
  final List<TxEntry> list;

  @override
  Widget build(BuildContext context) {
    final totals = <String, double>{};
    for (final t in list) {
      totals[t.type] = (totals[t.type] ?? 0) + t.amount;
    }
    final parts = <String>[
      if ((totals['income'] ?? 0) > 0)
        'Income ${controller.money(totals['income']!)}',
      if ((totals['expense'] ?? 0) > 0)
        'Expenses ${controller.money(totals['expense']!)}',
      if ((totals['saving'] ?? 0) > 0)
        'Savings ${controller.money(totals['saving']!)}',
      if ((totals['deduction'] ?? 0) > 0)
        'Deductions ${controller.money(totals['deduction']!)}',
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 2),
      child: Row(
        children: [
          const Icon(
            Icons.calendar_month_outlined,
            size: 17,
            color: HK.primary,
          ),
          const SizedBox(width: 7),
          Text(
            controller.fmtDate(date),
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              parts.join(' • '),
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: HK.muted, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal month selector used across the main sections.
/// Scrolls the selected month into view so it is never hidden off-screen
/// when an older month is being viewed.
class MonthTabs extends StatefulWidget {
  const MonthTabs({super.key, required this.controller});
  final AppController controller;

  @override
  State<MonthTabs> createState() => _MonthTabsState();
}

class _MonthTabsState extends State<MonthTabs> {
  final _scroll = ScrollController();
  final _keys = <String, GlobalKey>{};
  String? _lastShown;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _ensureSelectedVisible(String mk) {
    if (_lastShown == mk) return;
    _lastShown = mk;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[mk]?.currentContext;
      if (ctx != null && mounted) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.5,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final months = controller.db.allMonths(controller.viewMonth);
    _ensureSelectedVisible(controller.viewMonth);
    return SizedBox(
      height: 42,
      child: ListView.separated(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: months.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final mk = months[i];
          final selected = mk == controller.viewMonth;
          return AnimatedContainer(
            key: _keys.putIfAbsent(mk, () => GlobalKey()),
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            child: Material(
              color: selected ? HK.deep : Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                onTap: () => controller.setViewMonth(mk),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected
                          ? HK.deep
                          : (dark ? HK.lineDark : HK.line),
                    ),
                  ),
                  child: Text(
                    monthLabel(mk),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? Colors.white
                          : (dark ? HK.mutedDark : HK.muted),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

Future<void> showSuccessDialog(
  BuildContext context,
  String title,
  String message,
) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 8),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark
                  ? HK.softDark
                  : HK.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_rounded,
              color: Theme.of(context).brightness == Brightness.dark
                  ? HK.accent
                  : HK.primary,
              size: 36,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: HK.muted, fontSize: 14),
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
      actionsAlignment: MainAxisAlignment.center,
      actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
    ),
  );
}

Future<bool> showDeleteDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Delete entry',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        title,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
      ),
      content: Text(message, style: const TextStyle(fontSize: 14.5)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: HK.red,
            minimumSize: const Size(0, 48),
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
