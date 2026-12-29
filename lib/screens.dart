import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'data.dart';
import 'exports.dart';
import 'ui.dart';

/// Navigation callbacks provided by the app shell.
abstract class Nav {
  void go(String page);
  void openEditor({TxEntry? entry, String type = 'expense'});
  void openMonth(String month);
}

Future<void> handleDelete(
  BuildContext context,
  AppController c,
  TxEntry entry,
) async {
  if (c.db.confirmDelete) {
    final ok = await showDeleteDialog(
      context,
      title: 'Delete this entry?',
      message:
          '${entry.displayTitle} • ${c.money(entry.amount)}\nThis entry will be permanently removed from your records.',
    );
    if (!ok || !context.mounted) return;
  }
  await c.deleteEntry(entry.id);
  if (context.mounted) showSnack(context, 'Entry deleted');
}

Widget _pagePadding(Widget child) => ListView(
  padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
  children: [child],
);

// ---------------------------------------------------------------------------
// Calendar
// ---------------------------------------------------------------------------

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key, required this.c, required this.nav});
  final AppController c;
  final Nav nav;

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  String? selectedDay;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final mk = c.viewMonth;
    final parts = mk.split('-').map(int.parse).toList();
    final year = parts[0], month = parts[1];
    final mondayFirst = c.db.weekStart == 'monday';
    final first = DateTime(year, month, 1);
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final lead = mondayFirst
        ? (first.weekday - 1) % 7
        : first.weekday % 7; // Sunday-first offset
    final names = mondayFirst
        ? ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
        : ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    final today = dateKey(DateTime.now());

    final byDay = <int, ({double e, double i})>{};
    for (final t in c.db.txOf(mk)) {
      final d = int.tryParse(t.date.substring(8, 10)) ?? 0;
      final cur = byDay[d] ?? (e: 0.0, i: 0.0);
      byDay[d] = (
        e:
            cur.e +
            ((t.type == 'expense' || t.type == 'deduction') ? t.amount : 0),
        i: cur.i + (t.type == 'income' ? t.amount : 0),
      );
    }

    // A day picked in another month must not leak into this month's view.
    final effectiveDay =
        (selectedDay != null && selectedDay!.startsWith('$mk-'))
        ? selectedDay
        : null;
    final dayEntries = effectiveDay == null
        ? <TxEntry>[]
        : (c.db.tx.where((t) => t.date == effectiveDay).toList()
            ..sort((a, b) => b.id.compareTo(a.id)));

    return ListView(
      padding: const EdgeInsets.only(bottom: 110),
      children: [
        const SizedBox(height: 14),
        MonthTabs(controller: c),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            children: [
              SectionCard(
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => c.shiftViewMonth(-1),
                          icon: const Icon(Icons.chevron_left_rounded),
                          tooltip: 'Previous month',
                        ),
                        Expanded(
                          child: Text(
                            monthLabel(mk),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => c.shiftViewMonth(1),
                          icon: const Icon(Icons.chevron_right_rounded),
                          tooltip: 'Next month',
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        for (final n in names)
                          Expanded(
                            child: Text(
                              n,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: HK.muted,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: lead + daysInMonth,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            mainAxisSpacing: 5,
                            crossAxisSpacing: 5,
                            childAspectRatio: 0.82,
                          ),
                      itemBuilder: (context, i) {
                        if (i < lead) return const SizedBox.shrink();
                        final day = i - lead + 1;
                        final ds = '$mk-${day.toString().padLeft(2, '0')}';
                        final info = byDay[day];
                        final selected = ds == effectiveDay;
                        final isToday = ds == today;
                        return Material(
                          color: selected
                              ? HK.deep
                              : (isToday ? HK.accentSoft : Colors.transparent),
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            onTap: () => setState(() => selectedDay = ds),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isToday && !selected
                                      ? HK.accent
                                      : Colors.transparent,
                                ),
                              ),
                              padding: const EdgeInsets.only(top: 5),
                              child: Column(
                                children: [
                                  Text(
                                    '$day',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: selected ? Colors.white : null,
                                    ),
                                  ),
                                  if (c.db.calendarAmounts &&
                                      !c.db.hideAmounts &&
                                      info != null &&
                                      info.e > 0)
                                    Text(
                                      '-${shortNum(info.e)}',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? Colors.white70
                                            : HK.red,
                                      ),
                                    ),
                                  if (c.db.calendarAmounts &&
                                      !c.db.hideAmounts &&
                                      info != null &&
                                      info.i > 0)
                                    Text(
                                      '+${shortNum(info.i)}',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? Colors.white70
                                            : HK.accent,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionTitle(
                      effectiveDay == null
                          ? 'Day Record'
                          : 'Record for ${c.fmtDate(effectiveDay)}',
                    ),
                    if (effectiveDay == null)
                      const EmptyState(
                        'Tap any day in the calendar.',
                        'Its complete record will appear here.',
                        icon: Icons.touch_app_outlined,
                      )
                    else if (dayEntries.isEmpty)
                      const EmptyState(
                        'No entries on this day.',
                        'Use the + button to add that day\'s expense.',
                      )
                    else
                      for (final t in dayEntries)
                        TxRow(
                          controller: c,
                          entry: t,
                          showDate: false,
                          onEdit: () => widget.nav.openEditor(entry: t),
                          onDelete: () => handleDelete(context, c, t),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Records (grouped transactions with search + filters)
// ---------------------------------------------------------------------------

class RecordsPage extends StatefulWidget {
  const RecordsPage({super.key, required this.c, required this.nav});
  final AppController c;
  final Nav nav;

  @override
  State<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends State<RecordsPage> {
  String query = '';
  String typeFilter = '';
  String categoryFilter = '';

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final categories = c.db.tx.map((t) => t.category).toSet().toList()..sort();
    final q = query.toLowerCase();
    final rows = c.db.txOf(c.viewMonth).where((t) {
      if (typeFilter.isNotEmpty && t.type != typeFilter) return false;
      if (categoryFilter.isNotEmpty && t.category != categoryFilter) {
        return false;
      }
      if (q.isNotEmpty &&
          !'${t.displayTitle} ${t.category} ${t.note} ${t.reason} ${t.method}'
              .toLowerCase()
              .contains(q)) {
        return false;
      }
      return true;
    }).toList();
    final s = c.db.sums(c.viewMonth);

    return ListView(
      padding: const EdgeInsets.only(bottom: 110),
      children: [
        const SizedBox(height: 14),
        MonthTabs(controller: c),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            children: [
              TextField(
                onChanged: (v) => setState(() => query = v),
                decoration: const InputDecoration(
                  hintText: 'Search records',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final f in [
                      ('', 'All'),
                      ('income', 'Income'),
                      ('expense', 'Expenses'),
                      ('saving', 'Savings'),
                      ('deduction', 'Deductions'),
                    ]) ...[
                      ChoiceChip(
                        label: Text(f.$2),
                        selected: typeFilter == f.$1,
                        onSelected: (_) => setState(() => typeFilter = f.$1),
                        selectedColor: HK.accentSoft,
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: typeFilter == f.$1 ? HK.deep : HK.muted,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    DropdownButton<String>(
                      // Guard against a filter whose category no longer
                      // exists (e.g. after Delete All) — that would throw.
                      value: categories.contains(categoryFilter)
                          ? categoryFilter
                          : '',
                      underline: const SizedBox.shrink(),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('All Categories'),
                        ),
                        for (final cat in categories)
                          DropdownMenuItem(value: cat, child: Text(cat)),
                      ],
                      onChanged: (v) =>
                          setState(() => categoryFilter = v ?? ''),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionTitle(
                      'Transactions — ${monthLabel(c.viewMonth)}',
                      action: Text(
                        'Net ${c.money(s.balance)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: HK.primary,
                        ),
                      ),
                    ),
                    if (rows.isEmpty)
                      const EmptyState(
                        'No entries found.',
                        'Try another month, filter or search.',
                      )
                    else
                      GroupedTxList(
                        controller: c,
                        entries: rows,
                        onEdit: (t) => widget.nav.openEditor(entry: t),
                        onDelete: (t) => handleDelete(context, c, t),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Table view
// ---------------------------------------------------------------------------

class TablePage extends StatelessWidget {
  const TablePage({super.key, required this.c, required this.nav});
  final AppController c;
  final Nav nav;

  @override
  Widget build(BuildContext context) {
    final rows = c.db.txOf(c.viewMonth)
      ..sort((a, b) {
        final cmp = a.date.compareTo(b.date);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });
    return ListView(
      padding: const EdgeInsets.only(bottom: 110),
      children: [
        const SizedBox(height: 14),
        MonthTabs(controller: c),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: SectionCard(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: rows.isEmpty
                ? const EmptyState(
                    'No records in this month.',
                    'Entries will appear here in table form.',
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingTextStyle: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? HK.accent
                            : HK.deep,
                      ),
                      columns: const [
                        DataColumn(label: Text('Date')),
                        DataColumn(label: Text('Item')),
                        DataColumn(label: Text('Category')),
                        DataColumn(label: Text('Type')),
                        DataColumn(label: Text('Amount'), numeric: true),
                        DataColumn(label: Text('Actions')),
                      ],
                      rows: [
                        for (final t in rows)
                          DataRow(
                            cells: [
                              DataCell(Text(c.fmtDate(t.date))),
                              DataCell(
                                Text(
                                  t.displayTitle,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(Text(t.category)),
                              DataCell(Text(typeLabel(t.type))),
                              DataCell(
                                Text(
                                  c.signedMoney(t),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: HK.typeColor(t.type),
                                  ),
                                ),
                              ),
                              DataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () => nav.openEditor(entry: t),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Edit'),
                                    ),
                                    TextButton.icon(
                                      onPressed: () =>
                                          handleDelete(context, c, t),
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 16,
                                        color: HK.red,
                                      ),
                                      label: const Text(
                                        'Delete',
                                        style: TextStyle(color: HK.red),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Monthly Records + month detail
// ---------------------------------------------------------------------------

class MonthlyPage extends StatelessWidget {
  const MonthlyPage({super.key, required this.c, required this.nav});
  final AppController c;
  final Nav nav;

  @override
  Widget build(BuildContext context) {
    final months = c.db.allMonths(monthKey(DateTime.now()));
    return _pagePadding(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Monthly Records',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Every month, kept safe on this phone.',
            style: TextStyle(color: HK.muted),
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < months.length; i++) ...[
            Rise(
              index: i,
              child: _MonthRow(c: c, month: months[i], nav: nav),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _MonthRow extends StatelessWidget {
  const _MonthRow({required this.c, required this.month, required this.nav});
  final AppController c;
  final String month;
  final Nav nav;

  @override
  Widget build(BuildContext context) {
    final s = c.db.sums(month);
    final n = c.db.txOf(month).length;
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () => nav.openMonth(month),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: HK.line),
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: HK.accentSoft,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.calendar_month_rounded,
                  color: HK.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      monthLabel(month),
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$n records • Income ${c.money(s.income)} • '
                      'Expenses ${c.money(s.expense)} • Savings ${c.money(s.saving)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: HK.muted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 104),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    c.money(s.balance),
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: HK.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class MonthDetailPage extends StatelessWidget {
  const MonthDetailPage({super.key, required this.c, required this.nav});
  final AppController c;
  final Nav nav;

  @override
  Widget build(BuildContext context) {
    final mk = c.viewMonth;
    final s = c.db.sums(mk);
    final rows = c.db.txOf(mk);
    return _pagePadding(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${monthLabel(mk)} — Record',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              children: [
                KeyValueRow(
                  'Total Income',
                  c.money(s.income),
                  valueColor: HK.accent,
                ),
                KeyValueRow(
                  'Total Expenses',
                  c.money(s.expense),
                  valueColor: HK.red,
                ),
                KeyValueRow('Deductions', c.money(s.deduction)),
                KeyValueRow('Savings', c.money(s.saving), valueColor: HK.teal),
                const Divider(),
                KeyValueRow('Balance', c.money(s.balance)),
                KeyValueRow('Total Records', '${rows.length}'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            child: rows.isEmpty
                ? const EmptyState(
                    'No records in this month.',
                    'Entries for this month will appear here.',
                  )
                : GroupedTxList(
                    controller: c,
                    entries: rows,
                    ascending: true,
                    onEdit: (t) => nav.openEditor(entry: t),
                    onDelete: (t) => handleDelete(context, c, t),
                  ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Reports (category chart lives here only)
// ---------------------------------------------------------------------------

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key, required this.c, required this.nav});
  final AppController c;
  final Nav nav;

  @override
  Widget build(BuildContext context) {
    final mk = c.viewMonth;
    final s = c.db.sums(mk);
    final cats = c.db.categoryTotals(mk);
    final top = cats.isEmpty ? null : cats.first;
    final rate = s.income > 0
        ? math.max(0, (s.surplus / s.income * 100).round())
        : 0;
    final parts = mk.split('-').map(int.parse).toList();
    final daysInMonth = DateTime(parts[0], parts[1] + 1, 0).day;
    final now = DateTime.now();
    final elapsed = mk == monthKey(now)
        ? now.day
        : (mk.compareTo(monthKey(now)) < 0 ? daysInMonth : 0);
    final dailyAvg = elapsed > 0 ? (s.expense / elapsed).round() : 0;

    return ListView(
      padding: const EdgeInsets.only(bottom: 110),
      children: [
        const SizedBox(height: 14),
        MonthTabs(controller: c),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            children: [
              Rise(
                child: SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionTitle('Spending by Category'),
                      if (cats.isEmpty)
                        const EmptyState(
                          'No expense data yet',
                          'The chart will appear here once expenses are added.',
                          icon: Icons.pie_chart_outline_rounded,
                        )
                      else ...[
                        Center(
                          child: SizedBox(
                            width: 220,
                            height: 220,
                            child: CustomPaint(
                              painter: _DoughnutPainter(
                                values: cats.map((e) => e.value).toList(),
                                centerTop: c.money(
                                  cats.fold(0.0, (a, e) => a + e.value),
                                ),
                                centerBottom: 'Total Expenses',
                                textColor: Theme.of(
                                  context,
                                ).colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        for (var i = 0; i < cats.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: HK
                                        .chartColors[i % HK.chartColors.length],
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    '${categoryIcon(cats[i].key)} ${cats[i].key}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    '${c.money(cats[i].value)}  '
                                    '(${(cats[i].value / cats.fold(0.0, (a, e) => a + e.value) * 100).round()}%)',
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Rise(
                index: 1,
                child: SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionTitle('Weekly Spending'),
                      SizedBox(
                        height: 170,
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: _BarsPainter(
                            values: _weekly(c, mk),
                            labelColor: HK.muted,
                            hideAmounts: c.db.hideAmounts,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Rise(
                index: 2,
                child: SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionTitle('Monthly Report'),
                      KeyValueRow('Month', monthLabel(mk)),
                      KeyValueRow(
                        'Total Income',
                        c.money(s.income),
                        valueColor: HK.accent,
                      ),
                      KeyValueRow(
                        'Total Expenses',
                        c.money(s.expense),
                        valueColor: HK.red,
                      ),
                      KeyValueRow('Deductions (Minus)', c.money(s.deduction)),
                      KeyValueRow(
                        'Savings',
                        c.money(s.saving),
                        valueColor: HK.teal,
                      ),
                      KeyValueRow('Balance', c.money(s.balance)),
                      KeyValueRow('Savings Rate', '$rate%'),
                      KeyValueRow('Daily Average', c.money(dailyAvg)),
                      KeyValueRow(
                        'Highest Expense',
                        top == null
                            ? '-'
                            : '${top.key} — ${c.money(top.value)}',
                      ),
                      KeyValueRow('Total Entries', '${c.db.txOf(mk).length}'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<double> _weekly(AppController c, String mk) {
    final weeks = List<double>.filled(5, 0);
    for (final t in c.db.txOf(mk)) {
      if (t.type == 'expense' || t.type == 'deduction') {
        final day = int.tryParse(t.date.substring(8, 10)) ?? 1;
        weeks[math.min(4, (day - 1) ~/ 7)] += t.amount;
      }
    }
    return weeks;
  }
}

class _DoughnutPainter extends CustomPainter {
  _DoughnutPainter({
    required this.values,
    required this.centerTop,
    required this.centerBottom,
    required this.textColor,
  });
  final List<double> values;
  final String centerTop;
  final String centerBottom;
  final Color textColor;

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold(0.0, (a, b) => a + b);
    if (total <= 0) return;
    final rect = Offset.zero & size;
    final stroke = size.width * 0.21;
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] / total * math.pi * 2;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = HK.chartColors[i % HK.chartColors.length];
      canvas.drawArc(
        rect.deflate(stroke / 2 + 4),
        start,
        math.max(0, sweep - 0.012),
        false,
        paint,
      );
      start += sweep;
    }
    void text(
      String value,
      double dy,
      double fontSize,
      FontWeight weight,
      Color color,
    ) {
      final tp = TextPainter(
        text: TextSpan(
          text: value,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: weight,
            color: color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width * 0.62);
      tp.paint(
        canvas,
        Offset((size.width - tp.width) / 2, size.height / 2 + dy),
      );
    }

    text(centerTop, -24, 19, FontWeight.w800, textColor);
    text(centerBottom, 2, 12.5, FontWeight.w600, HK.muted);
  }

  @override
  bool shouldRepaint(_DoughnutPainter old) =>
      old.values != values || old.centerTop != centerTop;
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.values,
    required this.labelColor,
    this.hideAmounts = false,
  });
  final List<double> values;
  final Color labelColor;
  final bool hideAmounts;

  @override
  void paint(Canvas canvas, Size size) {
    final maxV = values.fold(1.0, math.max);
    const top = 26.0, bottom = 26.0;
    final chartH = size.height - top - bottom;
    final slot = size.width / values.length;
    final barW = math.min(52.0, slot * 0.55);
    for (var i = 0; i < values.length; i++) {
      final h = math.max(4.0, chartH * values[i] / maxV);
      final x = slot * i + (slot - barW) / 2;
      final y = top + chartH - h;
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(x, y, barW, h),
        topLeft: const Radius.circular(9),
        topRight: const Radius.circular(9),
      );
      final paint = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [HK.accent, HK.deep],
        ).createShader(Rect.fromLTWH(x, y, barW, h));
      canvas.drawRRect(rect, paint);
      void label(String value, double dy, FontWeight weight) {
        final tp = TextPainter(
          text: TextSpan(
            text: value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: weight,
              color: labelColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(slot * i + (slot - tp.width) / 2, dy));
      }

      label(hideAmounts ? '••' : shortNum(values[i]), y - 20, FontWeight.w700);
      label('Week ${i + 1}', top + chartH + 7, FontWeight.w600);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.values != values || old.hideAmounts != hideAmounts;
}

// ---------------------------------------------------------------------------
// Savings
// ---------------------------------------------------------------------------

class SavingsPage extends StatefulWidget {
  const SavingsPage({super.key, required this.c, required this.nav});
  final AppController c;
  final Nav nav;

  @override
  State<SavingsPage> createState() => _SavingsPageState();
}

class _SavingsPageState extends State<SavingsPage> {
  late final TextEditingController _goal;

  @override
  void initState() {
    super.initState();
    final g = widget.c.db.savingsGoal;
    _goal = TextEditingController(
      text: g > 0 ? (g == g.roundToDouble() ? g.toInt().toString() : '$g') : '',
    );
  }

  @override
  void dispose() {
    _goal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final all = c.db.tx.where((t) => t.type == 'saving').toList()
      ..sort((a, b) {
        final cmp = b.date.compareTo(a.date);
        return cmp != 0 ? cmp : b.id.compareTo(a.id);
      });
    final total = all.fold(0.0, (a, t) => a + t.amount);
    final goal = c.db.savingsGoal;
    final pct = goal > 0 ? math.min(1.0, total / goal) : 0.0;
    final byWhere = <String, double>{};
    for (final t in all) {
      final k = t.method.isEmpty ? 'Other' : t.method;
      byWhere[k] = (byWhere[k] ?? 0) + t.amount;
    }
    final where = byWhere.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    String whereIcon(String m) => switch (m) {
      'Bank Account' => '🏦',
      'Committee' => '🤲',
      'Cash at Home' => '🐷',
      'Mobile Wallet' => '📱',
      _ => '💰',
    };

    return _pagePadding(
      Column(
        children: [
          Rise(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: HK.heroGradient,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: HK.deep.withValues(alpha: 0.28),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Total Savings',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    c.money(total),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    goal > 0
                        ? 'Goal: ${c.money(goal)} • ${(pct * 100).round()}% achieved'
                        : 'No goal set yet. Set one below to track progress.',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: 9,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        HK.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Rise(
            index: 1,
            child: SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionTitle('Savings Goal'),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _goal,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Goal amount',
                            prefixText: '${c.db.currency} ',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 52),
                        ),
                        onPressed: () async {
                          c.db.settings['goal'] = parseAmount(_goal.text) ?? 0;
                          await c.persist();
                          if (context.mounted) {
                            showSnack(context, 'Savings goal saved');
                          }
                        },
                        child: const Text('Save'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Rise(
            index: 2,
            child: SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionTitle('Where Savings Are Kept'),
                  if (where.isEmpty)
                    const EmptyState(
                      'No savings yet.',
                      'Add a saving and choose where it is kept — bank, committee, cash at home or wallet.',
                      icon: Icons.savings_outlined,
                    )
                  else
                    for (final w in where)
                      KeyValueRow(
                        '${whereIcon(w.key)}  ${w.key}',
                        c.money(w.value),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Rise(
            index: 3,
            child: SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionTitle(
                    'Saving Entries',
                    action: TextButton.icon(
                      onPressed: () => widget.nav.openEditor(type: 'saving'),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add'),
                    ),
                  ),
                  if (all.isEmpty)
                    const EmptyState(
                      'No saving entries yet.',
                      'Small regular savings make a big difference.',
                    )
                  else
                    for (final t in all)
                      TxRow(
                        controller: c,
                        entry: t,
                        onEdit: () => widget.nav.openEditor(entry: t),
                        onDelete: () => handleDelete(context, c, t),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Profile
// ---------------------------------------------------------------------------

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.c, required this.nav});
  final AppController c;
  final Nav nav;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final Map<String, TextEditingController> _f;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    final p = widget.c.db.profile;
    _f = {
      for (final k in ['name', 'role', 'mobile', 'email', 'members', 'city'])
        k: TextEditingController(text: (p[k] ?? '').toString()),
    };
    for (final v in _f.values) {
      v.addListener(() {
        if (!_dirty && mounted) setState(() => _dirty = true);
      });
    }
  }

  @override
  void dispose() {
    for (final v in _f.values) {
      v.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 82,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final ext = picked.path.toLowerCase().endsWith('.png') ? 'png' : 'jpeg';
      widget.c.db.profile['photo'] =
          'data:image/$ext;base64,${base64Encode(bytes)}';
      await widget.c.persist();
      if (mounted) showSnack(context, 'Profile photo saved');
    } catch (_) {
      if (mounted) showSnack(context, 'Could not open that photo');
    }
  }

  Future<void> _save() async {
    final c = widget.c;
    for (final k in _f.keys) {
      c.db.profile[k] = _f[k]!.text.trim();
    }
    c.db.onboarded = true;
    await c.persist();
    if (!mounted) return;
    setState(() => _dirty = false);
    await showSuccessDialog(
      context,
      'Profile Saved',
      'Your details have been updated.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final photo = (c.db.profile['photo'] ?? '').toString();
    final photoImage = profilePhotoImage(photo);
    final name = c.db.profileName;
    final role = (c.db.profile['role'] ?? '').toString().trim().isEmpty
        ? 'Head of Family'
        : c.db.profile['role'].toString();
    final city = (c.db.profile['city'] ?? '').toString().trim();
    final members = (c.db.profile['members'] ?? '').toString().trim();
    final records = c.db.tx.length;
    final months = c.db.tx
        .map((t) => t.month)
        .where((m) => m.isNotEmpty)
        .toSet()
        .length;

    return _pagePadding(
      Column(
        children: [
          // Premium profile hero, same deep-green language as the dashboard.
          Rise(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
              decoration: BoxDecoration(
                gradient: HK.heroGradient,
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: HK.deep.withValues(alpha: 0.30),
                    blurRadius: 26,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -36,
                    top: -52,
                    child: Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.055),
                      ),
                    ),
                  ),
                  Column(
                    children: [
                      Stack(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: HK.accent.withValues(alpha: 0.85),
                                width: 2.4,
                              ),
                            ),
                            child: CircleAvatar(
                              radius: 52,
                              backgroundColor: Colors.white24,
                              backgroundImage: photoImage,
                              child: photoImage != null
                                  ? null
                                  : Text(
                                      initialLetter(name),
                                      style: const TextStyle(
                                        fontSize: 42,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Material(
                              color: HK.accent,
                              shape: const CircleBorder(),
                              elevation: 3,
                              child: InkWell(
                                onTap: _pickPhoto,
                                customBorder: const CircleBorder(),
                                child: const Padding(
                                  padding: EdgeInsets.all(9),
                                  child: Icon(
                                    Icons.photo_camera_outlined,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        name.isEmpty ? 'Your Name' : name,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Text(
                          role,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (city.isNotEmpty || members.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (city.isNotEmpty)
                              _HeroChip(
                                icon: Icons.location_city_outlined,
                                label: city,
                              ),
                            if (members.isNotEmpty)
                              _HeroChip(
                                icon: Icons.groups_outlined,
                                label: '$members family members',
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _HeroStat(
                                label: 'Records',
                                value: '$records',
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 32,
                              color: Colors.white24,
                            ),
                            Expanded(
                              child: _HeroStat(
                                label: 'Months tracked',
                                value: '$months',
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (photo.isNotEmpty)
                        TextButton.icon(
                          onPressed: () async {
                            c.db.profile['photo'] = '';
                            await c.persist();
                            if (context.mounted) {
                              showSnack(context, 'Profile photo removed');
                            }
                          },
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 17,
                            color: Colors.white70,
                          ),
                          label: const Text(
                            'Remove photo',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Rise(
            index: 1,
            child: SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionTitle(
                    'Your Details',
                    action: _dirty
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: dark ? HK.softDark : HK.accentSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Unsaved changes',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: dark ? HK.accent : HK.primary,
                              ),
                            ),
                          )
                        : null,
                  ),
                  _field(
                    'name',
                    'Full name',
                    Icons.person_outline,
                    capitalization: TextCapitalization.words,
                    action: TextInputAction.next,
                  ),
                  _field(
                    'role',
                    'Role',
                    Icons.family_restroom_outlined,
                    capitalization: TextCapitalization.words,
                    action: TextInputAction.next,
                  ),
                  _field(
                    'mobile',
                    'Mobile number',
                    Icons.phone_outlined,
                    keyboard: TextInputType.phone,
                    action: TextInputAction.next,
                  ),
                  _field(
                    'email',
                    'Email',
                    Icons.mail_outline,
                    keyboard: TextInputType.emailAddress,
                    action: TextInputAction.next,
                  ),
                  _field(
                    'members',
                    'Family members',
                    Icons.groups_outlined,
                    keyboard: TextInputType.number,
                    action: TextInputAction.next,
                  ),
                  _field(
                    'city',
                    'City',
                    Icons.location_city_outlined,
                    capitalization: TextCapitalization.words,
                    action: TextInputAction.done,
                  ),
                  const SizedBox(height: 6),
                  FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Save Profile'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Developed by Muhammad Saad Jadoon',
            style: TextStyle(color: HK.muted, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String key,
    String label,
    IconData icon, {
    TextInputType? keyboard,
    TextCapitalization capitalization = TextCapitalization.none,
    TextInputAction? action,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: _f[key],
        keyboardType: keyboard,
        textCapitalization: capitalization,
        textInputAction: action,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: Colors.white70),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white60,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Settings (exports, backup, preferences — no budget/income fields)
// ---------------------------------------------------------------------------

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.c, required this.nav});
  final AppController c;
  final Nav nav;

  Future<void> _deliver(
    BuildContext context,
    String name,
    List<int> bytes,
    String mime,
  ) async {
    final saved = await NativeBridge.saveToDownloads(
      name,
      Uint8List.fromList(bytes),
      mime,
    );
    if (!context.mounted) return;
    if (saved) {
      showSnack(context, 'File saved to Downloads');
    } else {
      final shared = await NativeBridge.shareFile(
        name,
        Uint8List.fromList(bytes),
        mime,
      );
      if (context.mounted && !shared) {
        showSnack(context, 'Could not save that file');
      }
    }
  }

  Future<void> _import(BuildContext context) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    final bytes = result?.files.single.bytes;
    if (bytes == null || !context.mounted) return;
    final parsed = AppDb.tryParse(utf8.decode(bytes, allowMalformed: true));
    if (parsed == null) {
      showSnack(context, 'Invalid backup file');
      return;
    }
    final ok = await showDeleteDialog(
      context,
      title: 'Restore this backup?',
      message:
          'It contains ${parsed.tx.length} records. Your current records will be replaced.',
      confirmLabel: 'Restore',
    );
    if (!ok || !context.mounted) return;
    // A restored backup is a set-up account; never drop the user back
    // into onboarding after a restore.
    parsed.onboarded = true;
    final rootContext = Navigator.of(context, rootNavigator: true).context;
    await c.replaceDb(parsed);
    if (rootContext.mounted) {
      await showSuccessDialog(
        rootContext,
        'Backup Restored',
        'All your records have been imported.',
      );
    }
  }

  /// Premium selection sheet used for currency / date format / week start.
  Future<void> _pickOption(
    BuildContext context, {
    required String title,
    required String value,
    required List<String> items,
    Map<String, String>? labels,
    required ValueChanged<String> onChanged,
  }) async {
    final all = items.contains(value) ? items : [value, ...items];
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        final dark = Theme.of(sheetContext).brightness == Brightness.dark;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                for (final item in all)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    tileColor: item == value
                        ? (dark ? HK.softDark : HK.accentSoft)
                        : null,
                    title: Text(
                      labels?[item] ?? item,
                      style: TextStyle(
                        fontWeight: item == value
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: item == value ? HK.primary : null,
                      ),
                    ),
                    trailing: item == value
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: HK.primary,
                          )
                        : null,
                    onTap: () => Navigator.of(sheetContext).pop(item),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = c.db.settings;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return _pagePadding(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Settings',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Preferences, privacy, exports and backup.',
            style: TextStyle(color: HK.muted, fontSize: 14),
          ),
          const SizedBox(height: 18),
          Rise(
            child: _group(
              context,
              icon: Icons.tune_rounded,
              title: 'Preferences',
              children: [
                _valueTile(
                  context,
                  icon: Icons.payments_outlined,
                  title: 'Currency',
                  subtitle: 'Symbol shown with every amount',
                  value: c.db.currency,
                  onTap: () => _pickOption(
                    context,
                    title: 'Currency',
                    value: c.db.currency,
                    items: const ['Rs.', 'PKR', '\$', '€', '£'],
                    onChanged: (v) async {
                      s['currency'] = v;
                      await c.persist();
                    },
                  ),
                ),
                _valueTile(
                  context,
                  icon: Icons.calendar_month_outlined,
                  title: 'Date format',
                  subtitle: 'How dates appear across the app',
                  value:
                      const {
                        'dmy': '31 Jan 2026',
                        'mdy': 'Jan 31, 2026',
                        'ymd': '2026-01-31',
                      }[c.db.dateFormat] ??
                      c.db.dateFormat,
                  onTap: () => _pickOption(
                    context,
                    title: 'Date format',
                    value: c.db.dateFormat,
                    items: const ['dmy', 'mdy', 'ymd'],
                    labels: const {
                      'dmy': '31 Jan 2026',
                      'mdy': 'Jan 31, 2026',
                      'ymd': '2026-01-31',
                    },
                    onChanged: (v) async {
                      s['dateFmt'] = v;
                      await c.persist();
                    },
                  ),
                ),
                _valueTile(
                  context,
                  icon: Icons.view_week_outlined,
                  title: 'Week starts on',
                  subtitle: 'First day of the calendar week',
                  value: c.db.weekStart == 'monday' ? 'Monday' : 'Sunday',
                  onTap: () => _pickOption(
                    context,
                    title: 'Week starts on',
                    value: c.db.weekStart,
                    items: const ['sunday', 'monday'],
                    labels: const {'sunday': 'Sunday', 'monday': 'Monday'},
                    onChanged: (v) async {
                      s['weekStart'] = v;
                      await c.persist();
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Rise(
            index: 1,
            child: _group(
              context,
              icon: Icons.shield_outlined,
              title: 'Privacy & Display',
              children: [
                _switchTile(
                  context,
                  icon: Icons.visibility_off_outlined,
                  title: 'Privacy — hide amounts',
                  subtitle: 'Show •••• instead of figures across the app',
                  value: c.db.hideAmounts,
                  onChanged: (v) async {
                    s['hideAmt'] = v;
                    await c.persist();
                  },
                ),
                _switchTile(
                  context,
                  icon: Icons.dark_mode_outlined,
                  title: 'Dark mode',
                  subtitle: 'Dark green night theme',
                  value: s['dark'] == true,
                  onChanged: (v) async {
                    s['dark'] = v;
                    await c.persist();
                  },
                ),
                _switchTile(
                  context,
                  icon: Icons.calendar_view_month_outlined,
                  title: 'Show amounts on calendar',
                  subtitle: 'Daily income and expense totals on each day',
                  value: c.db.calendarAmounts,
                  onChanged: (v) async {
                    s['calAmt'] = v;
                    await c.persist();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Rise(
            index: 2,
            child: _group(
              context,
              icon: Icons.notifications_outlined,
              title: 'Notifications & Safety',
              children: [
                _switchTile(
                  context,
                  icon: Icons.mark_email_read_outlined,
                  title: 'Month-end summary notification',
                  subtitle: 'Notify when a new month begins',
                  value: c.db.notifyEnabled,
                  onChanged: (v) async {
                    s['notify'] = v;
                    await c.persist();
                    if (v) await NativeBridge.requestNotifyPermission();
                  },
                ),
                _switchTile(
                  context,
                  icon: Icons.delete_sweep_outlined,
                  title: 'Confirm before deleting',
                  subtitle: 'Ask before an entry is removed',
                  value: c.db.confirmDelete,
                  onChanged: (v) async {
                    s['delConfirm'] = v;
                    await c.persist();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Rise(
            index: 3,
            child: _group(
              context,
              icon: Icons.ios_share_outlined,
              title: 'Export',
              children: [
                _actionTile(
                  context,
                  icon: Icons.picture_as_pdf_outlined,
                  title: 'Export PDF',
                  subtitle: 'Monthly statement for ${monthLabel(c.viewMonth)}',
                  onTap: () => _deliver(
                    context,
                    'HisaabKitaab-${c.viewMonth}.pdf',
                    buildPdf(c.db, c.viewMonth),
                    'application/pdf',
                  ),
                ),
                _actionTile(
                  context,
                  icon: Icons.table_chart_outlined,
                  title: 'Export Excel',
                  subtitle: 'All records in a real .xlsx file',
                  onTap: () => _deliver(
                    context,
                    'HisaabKitaab.xlsx',
                    buildXlsx(c.db),
                    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
                  ),
                ),
                _actionTile(
                  context,
                  icon: Icons.description_outlined,
                  title: 'Export CSV',
                  subtitle: 'All records as comma-separated values',
                  onTap: () => _deliver(
                    context,
                    'hisaab-kitaab.csv',
                    utf8.encode(buildCsv(c.db)),
                    'text/csv',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Rise(
            index: 4,
            child: _group(
              context,
              icon: Icons.backup_outlined,
              title: 'Data & Backup',
              children: [
                _actionTile(
                  context,
                  icon: Icons.cloud_upload_outlined,
                  title: 'Export Backup (JSON)',
                  subtitle: 'Full backup you can restore anytime',
                  onTap: () => _deliver(
                    context,
                    'hisaab-kitaab-backup.json',
                    utf8.encode(buildBackupJson(c.db)),
                    'application/json',
                  ),
                ),
                _actionTile(
                  context,
                  icon: Icons.cloud_download_outlined,
                  title: 'Import Backup (JSON)',
                  subtitle: 'Restore records from a backup file',
                  onTap: () => _import(context),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(58, 6, 4, 2),
                  child: Text(
                    '${c.db.tx.length} records stored on this phone',
                    style: const TextStyle(color: HK.muted, fontSize: 13),
                  ),
                ),
                const Divider(height: 22),
                _actionTile(
                  context,
                  icon: Icons.delete_forever_outlined,
                  title: 'Delete All Data',
                  subtitle: 'Remove every record, profile detail and setting',
                  danger: true,
                  onTap: () async {
                    final ok = await showDeleteDialog(
                      context,
                      title: 'Delete all data?',
                      message:
                          'Every record, profile detail and saved setting in the app will be permanently removed.',
                      confirmLabel: 'Delete everything',
                    );
                    if (!ok || !context.mounted) return;
                    // Capture the messenger first: deleting everything
                    // returns the app to onboarding, unmounting Settings.
                    final messenger = ScaffoldMessenger.of(context);
                    await c.replaceDb(AppDb());
                    messenger
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(content: Text('All data deleted')),
                      );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Rise(
            index: 5,
            child: _group(
              context,
              icon: Icons.info_outline,
              title: 'About',
              children: [
                _actionTile(
                  context,
                  icon: Icons.home_rounded,
                  title: 'About Hisaab Kitaab',
                  subtitle: 'What this app does',
                  trailingValue: 'v$kAppVersion',
                  onTap: () => nav.go('about'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(58, 8, 4, 2),
                  child: Text(
                    'Developed by Muhammad Saad Jadoon',
                    style: TextStyle(
                      color: dark ? HK.mutedDark : HK.muted,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _group(
    BuildContext context, {
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: dark ? HK.softDark : HK.accentSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: dark ? HK.accent : HK.primary,
                ),
              ),
              const SizedBox(width: 11),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  Widget _iconBox(BuildContext context, IconData icon, {bool danger = false}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = danger ? HK.red : (dark ? HK.accent : HK.primary);
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, color: color, size: 21),
    );
  }

  Widget _valueTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String value,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      leading: _iconBox(context, icon),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle, style: const TextStyle(color: HK.muted)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: HK.primary,
              ),
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, color: HK.muted),
        ],
      ),
      onTap: onTap,
    );
  }

  Widget _switchTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      secondary: _iconBox(context, icon),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle, style: const TextStyle(color: HK.muted)),
      value: value,
      activeThumbColor: HK.primary,
      onChanged: onChanged,
    );
  }

  Widget _actionTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool danger = false,
    String? trailingValue,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      leading: _iconBox(context, icon, danger: danger),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: danger ? HK.red : null,
        ),
      ),
      subtitle: Text(subtitle, style: const TextStyle(color: HK.muted)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailingValue != null)
            Text(
              trailingValue,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: HK.primary,
              ),
            ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, color: HK.muted),
        ],
      ),
      onTap: onTap,
    );
  }
}

// ---------------------------------------------------------------------------
// About
// ---------------------------------------------------------------------------

class AboutPage extends StatelessWidget {
  const AboutPage({super.key, required this.c});
  final AppController c;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final features = <(IconData, String, String)>[
      (
        Icons.dashboard_customize_outlined,
        'Premium dashboard',
        'Balance, income, expenses and savings for every month at a glance.',
      ),
      (
        Icons.calendar_month_outlined,
        'Calendar & records',
        'Every day and every month kept organised, grouped by date.',
      ),
      (
        Icons.insights_outlined,
        'Reports & charts',
        'See where the money goes, category by category.',
      ),
      (
        Icons.savings_outlined,
        'Savings tracking',
        'Bank, committee, cash at home or wallet — with a goal to aim for.',
      ),
      (
        Icons.ios_share_outlined,
        'Exports & backup',
        'PDF, Excel and CSV exports, plus a JSON backup you can restore anytime.',
      ),
      (
        Icons.lock_outline,
        'Private & offline',
        'No account, no ads. Your records stay on your own phone.',
      ),
    ];
    return _pagePadding(
      Column(
        children: [
          Rise(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
              decoration: BoxDecoration(
                gradient: HK.heroGradient,
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: HK.deep.withValues(alpha: 0.30),
                    blurRadius: 26,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: Image.asset(
                      'assets/icon_master.png',
                      width: 96,
                      height: 96,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Hisaab Kitaab',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Household Expense Manager',
                    style: TextStyle(color: Colors.white70, fontSize: 14.5),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    child: const Text(
                      'Version $kAppVersion',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Rise(
            index: 1,
            child: SectionCard(
              child: const Text(
                'Hisaab Kitaab keeps your whole household\'s money in one '
                'place — income, expenses, savings and deductions, month by '
                'month. Everything works offline and your records stay on '
                'your own phone. Export any month as PDF, Excel or CSV, and '
                'keep a JSON backup so your history is always safe.',
                style: TextStyle(fontSize: 15, height: 1.55),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Rise(
            index: 2,
            child: SectionCard(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 2, bottom: 6),
                    child: Text(
                      'What it does',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  for (final f in features)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 2,
                      ),
                      leading: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: (dark ? HK.accent : HK.primary).withValues(
                            alpha: dark ? 0.16 : 0.10,
                          ),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          f.$1,
                          color: dark ? HK.accent : HK.primary,
                          size: 21,
                        ),
                      ),
                      title: Text(
                        f.$2,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        f.$3,
                        style: const TextStyle(color: HK.muted),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Developed by Muhammad Saad Jadoon',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: dark ? HK.accent : HK.deep,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Made for families who keep their hisaab with care.',
            textAlign: TextAlign.center,
            style: TextStyle(color: HK.muted, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Add / Edit entry (full page)
// ---------------------------------------------------------------------------

class EditorPage extends StatefulWidget {
  const EditorPage({
    super.key,
    required this.c,
    required this.nav,
    this.entry,
    this.initialType = 'expense',
    required this.onDone,
  });
  final AppController c;
  final Nav nav;
  final TxEntry? entry;
  final String initialType;
  final VoidCallback onDone;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  late String type;
  late final TextEditingController _amount;
  late final TextEditingController _title;
  late final TextEditingController _place;
  late final TextEditingController _note;
  late final TextEditingController _reason;
  late String category;
  late String method;
  late String date;

  /// Last chosen category/method per type, so switching type and back
  /// does not lose the user's selection.
  final Map<String, String> _catByType = {};
  final Map<String, String> _methodByType = {};

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    type = e?.type ?? widget.initialType;
    _amount = TextEditingController(
      text: e == null
          ? ''
          : (e.amount == e.amount.roundToDouble()
                ? e.amount.toInt().toString()
                : e.amount.toString()),
    );
    _title = TextEditingController(text: e?.title ?? '');
    _place = TextEditingController(text: e?.place ?? '');
    _note = TextEditingController(text: e?.note ?? '');
    _reason = TextEditingController(text: e?.reason ?? '');
    // Keep an existing entry's category/method exactly as stored, even if
    // it came from an older version and is not in today's lists — editing
    // must never silently re-categorise a record.
    category = (e?.category ?? '').isEmpty
        ? kCategories[type]!.first[1]
        : e!.category;
    method = (e?.method ?? '').isEmpty ? kMethods[type]!.first : e!.method;
    _catByType[type] = category;
    _methodByType[type] = method;
    date = e?.date ?? dateKey(DateTime.now());
  }

  @override
  void dispose() {
    for (final v in [_amount, _title, _place, _note, _reason]) {
      v.dispose();
    }
    super.dispose();
  }

  void _setType(String t) {
    setState(() {
      _catByType[type] = category;
      _methodByType[type] = method;
      type = t;
      category = _catByType[t] ?? kCategories[t]!.first[1];
      method = _methodByType[t] ?? kMethods[t]!.first;
    });
  }

  Future<void> _pickCategory() async {
    final base = kCategories[type]!;
    // Include the entry's current category even if it is a legacy name.
    final cats = base.any((x) => x[1] == category)
        ? base
        : [
            [categoryIcon(category), category],
            ...base,
          ];
    var query = '';
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final dark = Theme.of(context).brightness == Brightness.dark;
            final filtered = query.trim().isEmpty
                ? cats
                : cats
                      .where(
                        (cat) => cat[1].toLowerCase().contains(
                          query.trim().toLowerCase(),
                        ),
                      )
                      .toList();
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 18,
                  right: 18,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Choose Category',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      autofocus: false,
                      onChanged: (v) => setSheetState(() => query = v),
                      decoration: const InputDecoration(
                        hintText: 'Search category',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Flexible(
                      child: filtered.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.symmetric(vertical: 28),
                              child: Center(
                                child: Text(
                                  'No category found',
                                  style: TextStyle(color: HK.muted),
                                ),
                              ),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              itemCount: filtered.length,
                              itemBuilder: (context, i) {
                                final cat = filtered[i];
                                final selected = cat[1] == category;
                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  tileColor: selected
                                      ? (dark
                                            ? const Color(0xFF173B2E)
                                            : HK.accentSoft)
                                      : null,
                                  leading: Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: dark
                                          ? const Color(0xFF16261E)
                                          : const Color(0xFFF0F7F3),
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      cat[0],
                                      style: const TextStyle(fontSize: 20),
                                    ),
                                  ),
                                  title: Text(
                                    cat[1],
                                    style: TextStyle(
                                      fontWeight: selected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: selected ? HK.primary : null,
                                    ),
                                  ),
                                  trailing: selected
                                      ? const Icon(
                                          Icons.check_circle_rounded,
                                          color: HK.primary,
                                        )
                                      : null,
                                  onTap: () =>
                                      Navigator.of(sheetContext).pop(cat[1]),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => category = picked);
    }
  }

  Future<void> _save() async {
    final amount = parseAmount(_amount.text);
    final title = _title.text.trim();
    if (amount == null || amount <= 0) {
      showSnack(context, 'Please enter a valid amount');
      return;
    }
    if (type == 'deduction' && _reason.text.trim().isEmpty) {
      showSnack(context, 'Please write the reason for this deduction');
      return;
    }
    final wasEdit = widget.entry != null;
    final entry = TxEntry(
      id: widget.entry?.id ?? DateTime.now().millisecondsSinceEpoch,
      type: type,
      amount: amount,
      title: title,
      category: category,
      date: date,
      method: method,
      place: _place.text.trim(),
      note: _note.text.trim(),
      reason: _reason.text.trim(),
    );
    await widget.c.upsert(entry);
    if (!mounted) return;
    // Capture a context that survives leaving the editor page.
    final rootContext = Navigator.of(context, rootNavigator: true).context;
    widget.onDone();
    if (!rootContext.mounted) return;
    await showSuccessDialog(
      rootContext,
      wasEdit ? 'Entry Updated' : 'Saved Successfully',
      '${typeLabel(type)} of ${widget.c.money(amount)} — ${title.isEmpty ? category : title} '
      '(${widget.c.fmtDate(date)})',
    );
  }

  @override
  Widget build(BuildContext context) {
    final titles = {
      'expense': 'Add Expense',
      'income': 'Add Income',
      'saving': 'Add Saving',
      'deduction': 'Add Deduction',
    };
    final subs = {
      'expense': 'Every expense is added to Total Expense automatically',
      'income': 'Tell us how this income was received',
      'saving':
          'Choose where this saving is kept — bank, committee, cash or wallet',
      'deduction': 'The reason for the deduction is required',
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 40),
      children: [
        Text(
          widget.entry != null ? 'Edit Entry' : titles[type]!,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(subs[type]!, style: const TextStyle(color: HK.muted)),
        const SizedBox(height: 20),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(
              value: 'expense',
              icon: Icon(Icons.shopping_bag_outlined),
              label: Text('Expense'),
            ),
            ButtonSegment(
              value: 'income',
              icon: Icon(Icons.payments_outlined),
              label: Text('Income'),
            ),
            ButtonSegment(
              value: 'saving',
              icon: Icon(Icons.savings_outlined),
              label: Text('Saving'),
            ),
            ButtonSegment(
              value: 'deduction',
              icon: Icon(Icons.content_cut_outlined),
              label: Text('Deduct'),
            ),
          ],
          selected: {type},
          onSelectionChanged: (s) => _setType(s.first),
          style: SegmentedButton.styleFrom(
            selectedBackgroundColor: HK.deep,
            selectedForegroundColor: Colors.white,
            foregroundColor: HK.muted,
          ),
        ),
        const SizedBox(height: 20),
        SectionCard(
          child: Column(
            children: [
              TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
                decoration: InputDecoration(
                  labelText: 'Amount',
                  prefixText: '${widget.c.db.currency} ',
                  prefixStyle: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Item / detail (optional)',
                  prefixIcon: Icon(Icons.edit_note_outlined),
                ),
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: _pickCategory,
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    prefixIcon: Icon(Icons.category_outlined),
                    suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
                  ),
                  child: Text(
                    '${categoryIcon(category)}  $category',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: () async {
                  final p = date.split('-').map(int.parse).toList();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime(p[0], p[1], p[2]),
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) {
                    setState(() => date = dateKey(picked));
                  }
                },
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date',
                    prefixIcon: Icon(Icons.calendar_month_outlined),
                  ),
                  child: Text(
                    widget.c.fmtDate(date),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                // Key by type+method so the field reflects the restored
                // selection after switching entry type.
                key: ValueKey('method-$type-$method'),
                initialValue: method,
                decoration: InputDecoration(
                  labelText: kMethodLabel[type],
                  prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
                ),
                items: [
                  // Keep a legacy method value selectable/visible.
                  if (!kMethods[type]!.contains(method))
                    DropdownMenuItem(value: method, child: Text(method)),
                  for (final m in kMethods[type]!)
                    DropdownMenuItem(value: m, child: Text(m)),
                ],
                onChanged: (v) => setState(() => method = v ?? method),
              ),
              if (kPlaceLabel.containsKey(type)) ...[
                const SizedBox(height: 14),
                TextField(
                  controller: _place,
                  decoration: InputDecoration(
                    labelText: kPlaceLabel[type],
                    prefixIcon: const Icon(Icons.place_outlined),
                  ),
                ),
              ],
              if (type == 'deduction') ...[
                const SizedBox(height: 14),
                TextField(
                  controller: _reason,
                  decoration: const InputDecoration(
                    labelText: 'Reason for deduction *',
                    prefixIcon: Icon(Icons.content_cut_outlined),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: _note,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.check_rounded),
          label: Text(widget.entry != null ? 'Save Changes' : 'Save Entry'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: widget.onDone, child: const Text('Cancel')),
        if (widget.entry != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: HK.red,
              side: const BorderSide(color: HK.red),
            ),
            onPressed: () async {
              final entry = widget.entry!;
              if (widget.c.db.confirmDelete) {
                final ok = await showDeleteDialog(
                  context,
                  title: 'Delete this entry?',
                  message:
                      '${entry.displayTitle} • ${widget.c.money(entry.amount)}\nThis entry will be permanently removed from your records.',
                );
                if (!ok || !context.mounted) return;
              }
              await widget.c.deleteEntry(entry.id);
              if (!context.mounted) return;
              final rootContext = Navigator.of(
                context,
                rootNavigator: true,
              ).context;
              widget.onDone();
              if (!rootContext.mounted) return;
              await showSuccessDialog(
                rootContext,
                'Entry Deleted',
                'The entry has been removed from your records.',
              );
            },
            icon: const Icon(Icons.delete_outline),
            label: const Text('Delete Entry'),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Onboarding (first launch only)
// ---------------------------------------------------------------------------

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, required this.c});
  final AppController c;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _name = TextEditingController();
  final _role = TextEditingController(text: 'Head of Family');
  final _mobile = TextEditingController();
  final _city = TextEditingController();

  @override
  void dispose() {
    for (final v in [_name, _role, _mobile, _city]) {
      v.dispose();
    }
    super.dispose();
  }

  Future<void> _finish({required bool skip}) async {
    final c = widget.c;
    if (!skip) {
      final name = _name.text.trim();
      if (name.isEmpty) {
        showSnack(context, 'Please enter your full name');
        return;
      }
      c.db.profile['name'] = name;
      c.db.profile['role'] = _role.text.trim().isEmpty
          ? 'Head of Family'
          : _role.text.trim();
      c.db.profile['mobile'] = _mobile.text.trim();
      c.db.profile['city'] = _city.text.trim();
    }
    c.db.onboarded = true;
    await c.persist();
    if (!mounted) return;
    if (skip) {
      showSnack(context, 'You can add your details anytime from Profile');
    } else {
      await showSuccessDialog(
        context,
        'Welcome, ${_name.text.trim()}!',
        'Your account is set up. Start by adding your first income or expense.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: HK.heroGradient),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 36, 24, 32),
            children: [
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Image.asset(
                    'assets/icon_master.png',
                    width: 96,
                    height: 96,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Hisaab Kitaab',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Your household\'s complete hisaab —\nincome, expenses and savings, month by month.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 15),
              ),
              const SizedBox(height: 30),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tell us about yourself',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'This stays on your phone.',
                      style: TextStyle(color: HK.muted),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Full name *',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _role,
                      decoration: const InputDecoration(
                        labelText: 'Role',
                        prefixIcon: Icon(Icons.family_restroom_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _mobile,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Mobile number (optional)',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _city,
                      decoration: const InputDecoration(
                        labelText: 'City (optional)',
                        prefixIcon: Icon(Icons.location_city_outlined),
                      ),
                    ),
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: () => _finish(skip: false),
                      child: const Text('Get Started'),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        onPressed: () => _finish(skip: true),
                        child: const Text('Skip for now'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Developed by Muhammad Saad Jadoon',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white60,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
