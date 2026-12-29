import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data.dart';
import 'screens.dart';
import 'ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HisaabKitaabApp());
}

class HisaabKitaabApp extends StatefulWidget {
  const HisaabKitaabApp({super.key});

  @override
  State<HisaabKitaabApp> createState() => _HisaabKitaabAppState();
}

class _HisaabKitaabAppState extends State<HisaabKitaabApp> {
  AppController? _controller;
  Object? _error;
  bool _dark = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller?.removeListener(_syncTheme);
    super.dispose();
  }

  /// MaterialApp sits above the controller's ListenableBuilder, so the
  /// dark-mode setting must rebuild the app shell itself when it flips.
  void _syncTheme() {
    final dark = _controller?.db.settings['dark'] == true;
    if (dark != _dark && mounted) setState(() => _dark = dark);
  }

  Future<void> _load() async {
    try {
      final store = DbStore();
      final db = await store.load();
      final controller = AppController(db, store);
      await _checkNewMonth(controller);
      controller.addListener(_syncTheme);
      if (mounted) {
        setState(() {
          _controller = controller;
          _dark = db.settings['dark'] == true;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  /// When a new month begins, surface last month's summary (banner + bell +
  /// phone notification), exactly like the previous version.
  Future<void> _checkNewMonth(AppController c) async {
    final nowMk = monthKey(DateTime.now());
    final db = c.db;
    if (db.lastMonth.isNotEmpty && db.lastMonth != nowMk) {
      final prev = db.lastMonth;
      if (db.notified[prev] != true && db.txOf(prev).isNotEmpty) {
        db.notified[prev] = true;
        final s = db.sums(prev);
        c.monthBanner =
            'A new month has started. Your ${monthLabel(prev)} summary is '
            'ready — Expenses ${c.money(s.expense)}, Savings ${c.money(s.saving)}.';
        if (db.notifyEnabled) {
          await NativeBridge.notify(
            '${monthLabel(prev)} summary is ready',
            'Expenses ${c.money(s.expense)} • Savings ${c.money(s.saving)} '
                '• Balance ${c.money(s.balance)}',
          );
        }
      }
    }
    db.lastMonth = nowMk;
    await c.store.save(db);
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    return MaterialApp(
      title: 'Hisaab Kitaab',
      debugShowCheckedModeBanner: false,
      theme: hkTheme(Brightness.light),
      darkTheme: hkTheme(Brightness.dark),
      themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
      home: _error != null
          ? Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Something went wrong while loading your records.\n$_error',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: () {
                          setState(() => _error = null);
                          _load();
                        },
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : c == null
          ? const _Splash()
          : ListenableBuilder(
              listenable: c,
              builder: (context, _) =>
                  c.db.onboarded ? Shell(controller: c) : OnboardingPage(c: c),
            ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: HK.heroGradient),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Image.asset(
                  'assets/icon_master.png',
                  width: 104,
                  height: 104,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Hisaab Kitaab',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 22),
              const CircularProgressIndicator(color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shell: premium header, right drawer, five-destination bottom navigation
// ---------------------------------------------------------------------------

class Shell extends StatefulWidget {
  const Shell({super.key, required this.controller});
  final AppController controller;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> implements Nav {
  static const _tabs = ['home', 'calendar', 'records', 'reports', 'savings'];

  /// Real navigation history. Every sub-page (Settings, About, Profile,
  /// Table, Monthly Records, month detail, entry editor) is pushed onto
  /// this stack, so the system back button and the swipe/predictive back
  /// gesture always return to the page the user actually came from —
  /// e.g. About → Settings, Settings → the section it was opened from,
  /// editor → its origin section. Bottom-tab pages are roots: selecting
  /// one resets the stack, Back from a non-Home tab goes to Home, and
  /// Back on Home exits the app.
  final List<String> _history = ['home'];
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  String _lastTab = 'home';
  TxEntry? _editing;
  String _editorType = 'expense';
  int _editorNonce = 0;

  AppController get c => widget.controller;
  String get _page => _history.last;

  void _push(String page) {
    if (_history.last == page) return;
    setState(() {
      _history.add(page);
      if (_history.length > 30) _history.removeAt(1);
    });
  }

  void _goTab(String tab) {
    setState(() {
      _lastTab = tab;
      _history
        ..clear()
        ..add(tab);
    });
  }

  @override
  void go(String page) {
    if (_tabs.contains(page)) {
      _goTab(page);
    } else {
      _push(page);
    }
  }

  @override
  void openMonth(String month) {
    c.setViewMonth(month);
    _push('monthDetail');
  }

  @override
  void openEditor({TxEntry? entry, String type = 'expense'}) {
    setState(() {
      _editing = entry;
      _editorType = type;
      _editorNonce++;
    });
    _push('editor');
  }

  void _closeEditor() {
    if (_page == 'editor' && _history.length > 1) {
      setState(() => _history.removeLast());
    }
  }

  /// Back handling for the whole shell (button + swipe gesture):
  /// close the drawer first if it is open, otherwise pop one history
  /// entry, fall back to Home from a root tab, and exit from Home.
  void _handleBack() {
    final scaffold = _scaffoldKey.currentState;
    if (scaffold != null && scaffold.isEndDrawerOpen) {
      scaffold.closeEndDrawer();
      return;
    }
    if (_history.length > 1) {
      setState(() => _history.removeLast());
    } else if (_page != 'home') {
      _goTab('home');
    } else {
      SystemNavigator.pop();
    }
  }

  int get _tabIndex {
    final i = _tabs.indexOf(_page);
    if (i >= 0) return i;
    return switch (_page) {
      'monthly' || 'monthDetail' || 'table' => 2,
      _ => _tabs.indexOf(_lastTab),
    };
  }

  Future<void> _openSummary() async {
    final mk = c.viewMonth;
    final s = c.db.sums(mk);
    final cats = c.db.categoryTotals(mk);
    final top = cats.isEmpty ? null : cats.first;
    final rate = s.income > 0
        ? (s.surplus / s.income * 100).clamp(0, 999).round()
        : 0;
    if (c.db.notifyEnabled) {
      await NativeBridge.notify(
        '${monthLabel(mk)} — Hisaab Kitaab',
        'Expenses ${c.money(s.expense)} • Income ${c.money(s.income)} '
            '• Savings ${c.money(s.saving)} • Balance ${c.money(s.balance)}',
      );
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Month Summary — ${monthLabel(mk)}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
              KeyValueRow('Deductions (Minus)', c.money(s.deduction)),
              KeyValueRow('Savings', c.money(s.saving), valueColor: HK.teal),
              const Divider(),
              KeyValueRow('Final Balance', c.money(s.balance)),
              KeyValueRow('Savings Rate', '$rate%'),
              KeyValueRow(
                'Highest Expense',
                top == null ? '-' : '${top.key} (${c.money(top.value)})',
              ),
              const SizedBox(height: 10),
              const Text(
                'This summary is also sent as a phone notification when a '
                'new month begins (on opening the app).',
                style: TextStyle(color: HK.muted, fontSize: 12.5),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inEditor = _page == 'editor';
    // The Add Entry button belongs to the record sections; it would only
    // cover content on Profile / Settings / About.
    final showFab =
        !inEditor &&
        _page != 'profile' &&
        _page != 'settings' &&
        _page != 'about';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        key: _scaffoldKey,
        endDrawer: _Drawer(c: c, nav: this, current: _page),
        body: Column(
          children: [
            _Header(
              c: c,
              // Badge only while a fresh month summary is waiting; it
              // clears once the banner is dismissed.
              showBellBadge: c.monthBanner != null,
              onBell: _openSummary,
            ),
            Expanded(child: _body()),
          ],
        ),
        floatingActionButton: showFab
            ? FloatingActionButton.extended(
                onPressed: () => openEditor(),
                backgroundColor: HK.deep,
                foregroundColor: Colors.white,
                elevation: 4,
                icon: const Icon(Icons.add_rounded),
                label: const Text(
                  'Add Entry',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              )
            : null,
        bottomNavigationBar: inEditor
            ? null
            : _PremiumBottomBar(
                selectedIndex: _tabIndex,
                onSelected: (i) => _goTab(_tabs[i]),
              ),
      ),
    );
  }

  Widget _body() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.015),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey('$_page-$_editorNonce'),
        child: switch (_page) {
          'calendar' => CalendarPage(c: c, nav: this),
          'records' => RecordsPage(c: c, nav: this),
          'reports' => ReportsPage(c: c, nav: this),
          'savings' => SavingsPage(c: c, nav: this),
          'table' => TablePage(c: c, nav: this),
          'monthly' => MonthlyPage(c: c, nav: this),
          'monthDetail' => MonthDetailPage(c: c, nav: this),
          'profile' => ProfilePage(c: c, nav: this),
          'settings' => SettingsPage(c: c, nav: this),
          'about' => AboutPage(c: c),
          'editor' => EditorPage(
            c: c,
            nav: this,
            entry: _editing,
            initialType: _editorType,
            onDone: _closeEditor,
          ),
          _ => DashboardPage(c: c, nav: this),
        },
      ),
    );
  }
}

/// Premium floating bottom navigation: a rounded, elevated bar with an
/// animated deep-green pill that glides behind the selected tab, filled
/// icon + label in white when selected, outlined icon when not.
class _PremiumBottomBar extends StatelessWidget {
  const _PremiumBottomBar({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const _items = <(IconData, IconData, String)>[
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.calendar_month_outlined, Icons.calendar_month_rounded, 'Calendar'),
    (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Records'),
    (Icons.insights_outlined, Icons.insights_rounded, 'Reports'),
    (Icons.savings_outlined, Icons.savings_rounded, 'Savings'),
  ];

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 6, 16, 12 + bottomInset),
      child: Container(
        height: 70,
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF10231B) : Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: dark ? const Color(0xFF24473A) : HK.line),
          boxShadow: [
            BoxShadow(
              color: HK.deep.withValues(alpha: dark ? 0.45 : 0.16),
              blurRadius: 28,
              spreadRadius: -4,
              offset: const Offset(0, 12),
            ),
            BoxShadow(
              color: HK.deep.withValues(alpha: 0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final segW = constraints.maxWidth / _items.length;
            return Stack(
              children: [
                // Animated selected pill gliding behind the active tab.
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 340),
                  curve: Curves.easeOutCubic,
                  left: selectedIndex * segW + 6,
                  top: 8,
                  width: segW - 12,
                  height: 54,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [HK.primary, HK.deep],
                      ),
                      borderRadius: BorderRadius.circular(19),
                      boxShadow: [
                        BoxShadow(
                          color: HK.primary.withValues(alpha: 0.38),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < _items.length; i++)
                      Expanded(
                        child: _BottomBarItem(
                          outlinedIcon: _items[i].$1,
                          filledIcon: _items[i].$2,
                          label: _items[i].$3,
                          selected: i == selectedIndex,
                          dark: dark,
                          onTap: () => onSelected(i),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BottomBarItem extends StatelessWidget {
  const _BottomBarItem({
    required this.outlinedIcon,
    required this.filledIcon,
    required this.label,
    required this.selected,
    required this.dark,
    required this.onTap,
  });

  final IconData outlinedIcon;
  final IconData filledIcon;
  final String label;
  final bool selected;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final idleColor = dark ? const Color(0xFF9DB4A9) : HK.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(26),
        splashColor: HK.accent.withValues(alpha: 0.12),
        highlightColor: Colors.transparent,
        child: SizedBox(
          height: 70,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.12 : 1.0,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                child: Icon(
                  selected ? filledIcon : outlinedIcon,
                  size: 24,
                  color: selected ? Colors.white : idleColor,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 220),
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.0,
                  letterSpacing: 0.1,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? Colors.white : idleColor,
                ),
                child: Text(label, maxLines: 1, overflow: TextOverflow.clip),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.c,
    required this.showBellBadge,
    required this.onBell,
  });
  final AppController c;
  final bool showBellBadge;
  final VoidCallback onBell;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: HK.heroGradient),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 10, 14),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Image.asset(
                  'assets/icon_master.png',
                  width: 44,
                  height: 44,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Hisaab Kitaab',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      monthLabel(c.viewMonth),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Stack(
                children: [
                  IconButton(
                    onPressed: onBell,
                    tooltip: 'Month summary',
                    icon: const Icon(
                      Icons.notifications_outlined,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  if (showBellBadge)
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: HK.amber,
                          shape: BoxShape.circle,
                          border: Border.all(color: HK.deep, width: 1.6),
                        ),
                      ),
                    ),
                ],
              ),
              Builder(
                builder: (context) => IconButton(
                  onPressed: () => Scaffold.of(context).openEndDrawer(),
                  tooltip: 'Menu',
                  icon: const Icon(
                    Icons.menu_rounded,
                    color: Colors.white,
                    size: 27,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Drawer extends StatelessWidget {
  const _Drawer({required this.c, required this.nav, required this.current});
  final AppController c;
  final Nav nav;
  final String current;

  @override
  Widget build(BuildContext context) {
    final photo = (c.db.profile['photo'] ?? '').toString();
    final name = c.db.profileName;
    final items = <(String, IconData, String)>[
      ('home', Icons.home_outlined, 'Dashboard'),
      ('calendar', Icons.calendar_month_outlined, 'Calendar'),
      ('records', Icons.receipt_long_outlined, 'Transactions'),
      ('table', Icons.table_chart_outlined, 'Table View'),
      ('reports', Icons.insights_outlined, 'Reports & Charts'),
      ('monthly', Icons.folder_open_outlined, 'Monthly Records'),
      ('savings', Icons.savings_outlined, 'Savings'),
      ('profile', Icons.person_outline, 'Profile'),
      ('settings', Icons.settings_outlined, 'Settings'),
      ('about', Icons.info_outline, 'About'),
    ];
    return Drawer(
      backgroundColor: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
              decoration: const BoxDecoration(gradient: HK.heroGradient),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: Colors.white24,
                    backgroundImage: profilePhotoImage(photo),
                    child: profilePhotoImage(photo) != null
                        ? null
                        : Text(
                            initialLetter(name),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    name.isEmpty ? 'Hisaab Kitaab' : name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    (c.db.profile['role'] ?? '').toString().trim().isEmpty
                        ? 'Head of Family'
                        : c.db.profile['role'].toString(),
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 10,
                ),
                children: [
                  for (final item in items)
                    ListTile(
                      leading: Icon(
                        item.$2,
                        color: current == item.$1
                            ? (Theme.of(context).brightness == Brightness.dark
                                  ? HK.accent
                                  : HK.primary)
                            : HK.muted,
                      ),
                      title: Text(
                        item.$3,
                        style: TextStyle(
                          fontWeight: current == item.$1
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: current == item.$1
                              ? (Theme.of(context).brightness == Brightness.dark
                                    ? HK.accent
                                    : HK.deep)
                              : null,
                        ),
                      ),
                      selected: current == item.$1,
                      selectedTileColor:
                          Theme.of(context).brightness == Brightness.dark
                          ? HK.softDark
                          : HK.accentSoft.withValues(alpha: 0.55),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        nav.go(item.$1);
                      },
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            const Padding(
              padding: EdgeInsets.fromLTRB(22, 14, 22, 18),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Developed by Muhammad Saad Jadoon',
                  style: TextStyle(
                    color: HK.muted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Dashboard — premium home
// ---------------------------------------------------------------------------

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.c, required this.nav});
  final AppController c;
  final Nav nav;

  @override
  Widget build(BuildContext context) {
    final mk = c.viewMonth;
    final s = c.db.sums(mk);
    final entries = c.db.txOf(mk);
    final now = DateTime.now();
    final nowMk = monthKey(now);
    final firstName = c.db.profileName.trim().split(RegExp(r'\s+')).first;
    final greeting = now.hour < 12
        ? 'Good morning'
        : (now.hour < 17 ? 'Good afternoon' : 'Good evening');
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    final dateLine =
        '${weekdays[now.weekday - 1]}, ${now.day} ${monthLabel(nowMk).split(' ').first} ${now.year}';

    final expenseRatio = s.income > 0 ? s.expense / s.income : 0.0;
    final savingsRate = s.income > 0 ? (s.saving / s.income * 100).round() : 0;
    final (status, statusColor) = switch (true) {
      _ when entries.isEmpty => ('No activity', HK.muted),
      _ when s.balance < 0 => ('Needs attention', HK.red),
      _ when savingsRate >= 15 => ('Healthy month', HK.accent),
      _ when expenseRatio <= 0.8 => ('On track', HK.accent),
      _ => ('Watch spending', HK.amber),
    };

    final cats = c.db.categoryTotals(mk);
    final top = cats.isEmpty ? null : cats.first;
    final parts = mk.split('-').map(int.parse).toList();
    final daysInMonth = DateTime(parts[0], parts[1] + 1, 0).day;
    final elapsed = mk == nowMk
        ? now.day
        : (mk.compareTo(nowMk) < 0 ? daysInMonth : 0);
    final dailyAvg = elapsed > 0 ? (s.expense / elapsed).round() : 0;
    final monthProgress = daysInMonth > 0
        ? (elapsed / daysInMonth * 100).round()
        : 0;
    final recent = [...entries]
      ..sort((a, b) {
        final cmp = b.date.compareTo(a.date);
        return cmp != 0 ? cmp : b.id.compareTo(a.id);
      });

    return ListView(
      padding: const EdgeInsets.only(bottom: 118),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Rise(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dateLine,
                  style: const TextStyle(
                    color: HK.muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  firstName.isEmpty
                      ? 'Welcome to Hisaab Kitaab'
                      : '$greeting, $firstName',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  mk == nowMk
                      ? 'A clear view of your household income, spending and savings.'
                      : 'You are viewing the complete record for ${monthLabel(mk)}.',
                  style: const TextStyle(color: HK.muted, fontSize: 14),
                ),
              ],
            ),
          ),
        ),
        if (c.monthBanner != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: HK.accentSoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: HK.accent.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.mark_email_read_outlined, color: HK.primary),
                  const SizedBox(width: 12),
                  Expanded(child: Text(c.monthBanner!)),
                  IconButton(
                    onPressed: () {
                      c.monthBanner = null;
                      c.refresh();
                    },
                    icon: const Icon(Icons.close_rounded, size: 19),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 18),
        MonthTabs(controller: c),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            children: [
              Rise(
                index: 1,
                child: _HeroPanel(
                  c: c,
                  month: mk,
                  sums: s,
                  status: status,
                  statusColor: statusColor,
                  hasEntries: entries.isNotEmpty,
                ),
              ),
              const SizedBox(height: 16),
              Rise(
                index: 2,
                child: Row(
                  children: [
                    Expanded(
                      child: _OverviewCard(
                        label: 'Income',
                        value: c.money(s.income),
                        icon: Icons.arrow_downward_rounded,
                        color: HK.accent,
                        hint: 'Tap to add',
                        onTap: () => nav.openEditor(type: 'income'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _OverviewCard(
                        label: 'Expenses',
                        value: c.money(s.expense),
                        icon: Icons.arrow_upward_rounded,
                        color: HK.red,
                        hint: 'Auto total',
                        onTap: () => nav.go('records'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _OverviewCard(
                        label: 'Savings',
                        value: c.money(s.saving),
                        icon: Icons.savings_outlined,
                        color: HK.teal,
                        hint: 'Tap to add',
                        onTap: () => nav.openEditor(type: 'saving'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Rise(
                index: 3,
                child: SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionTitle('Monthly Snapshot'),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                        childAspectRatio:
                            MediaQuery.of(context).size.width < 370
                            ? 1.32
                            : 1.55,
                        children: [
                          _SnapshotMetric(
                            label: 'Largest category',
                            value: top?.key ?? 'No expenses yet',
                            sub: top == null
                                ? 'Add an expense to see this'
                                : '${c.money(top.value)} spent this month',
                          ),
                          _SnapshotMetric(
                            label: 'Daily average',
                            value: c.money(dailyAvg),
                            sub: elapsed > 0
                                ? 'Across $elapsed day${elapsed == 1 ? '' : 's'} of this month'
                                : 'No completed days yet',
                          ),
                          _SnapshotMetric(
                            label: 'Savings rate',
                            value: '$savingsRate%',
                            sub: s.income > 0
                                ? '${c.money(s.saving)} set aside from income'
                                : 'Add income to calculate this',
                          ),
                          _SnapshotMetric(
                            label: 'Month progress',
                            value: mk.compareTo(nowMk) > 0
                                ? 'Not started'
                                : 'Day $elapsed of $daysInMonth',
                            sub: mk.compareTo(nowMk) > 0
                                ? 'This month has not begun'
                                : '$monthProgress% of the month has passed',
                            progress: monthProgress / 100,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Rise(
                index: 4,
                child: SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionTitle(
                        'Recent Activity',
                        action: TextButton(
                          onPressed: () => nav.go('records'),
                          child: const Text('View all'),
                        ),
                      ),
                      if (recent.isEmpty)
                        const EmptyState(
                          'No activity yet',
                          'Your latest entries for this month will appear here.',
                        )
                      else
                        for (final t in recent.take(6))
                          TxRow(
                            controller: c,
                            entry: t,
                            onEdit: () => nav.openEditor(entry: t),
                            onDelete: () => handleDelete(context, c, t),
                          ),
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
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({
    required this.c,
    required this.month,
    required this.sums,
    required this.status,
    required this.statusColor,
    required this.hasEntries,
  });
  final AppController c;
  final String month;
  final MonthSums sums;
  final String status;
  final Color statusColor;
  final bool hasEntries;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: HK.heroGradient,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: HK.deep.withValues(alpha: 0.32),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -34,
            top: -44,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.055),
              ),
            ),
          ),
          Positioned(
            right: 34,
            bottom: -64,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: HK.accent.withValues(alpha: 0.14),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      monthLabel(month),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          status,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Balance',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  c.money(sums.balance),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                hasEntries
                    ? 'After expenses, savings and deductions in ${monthLabel(month)}.'
                    : 'Add your first entry to start tracking this month.',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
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
                      child: _HeroFigure(
                        label: 'Income',
                        value: c.money(sums.income),
                      ),
                    ),
                    Container(width: 1, height: 34, color: Colors.white24),
                    Expanded(
                      child: _HeroFigure(
                        label: 'Expenses',
                        value: c.money(sums.expense),
                      ),
                    ),
                    Container(width: 1, height: 34, color: Colors.white24),
                    Expanded(
                      child: _HeroFigure(
                        label: 'Savings',
                        value: c.money(sums.saving),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroFigure extends StatelessWidget {
  const _HeroFigure({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white60,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.hint,
    required this.onTap,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Theme.of(context).brightness == Brightness.dark
                  ? HK.lineDark
                  : HK.line,
            ),
            boxShadow: [
              BoxShadow(
                color: HK.deep.withValues(alpha: 0.05),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 12),
              Text(
                label,
                style: const TextStyle(
                  color: HK.muted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                hint,
                style: TextStyle(
                  color: color,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SnapshotMetric extends StatelessWidget {
  const _SnapshotMetric({
    required this.label,
    required this.value,
    required this.sub,
    this.progress,
  });
  final String label;
  final String value;
  final String sub;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF16261E)
            : const Color(0xFFF7FAF8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HK.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              color: HK.muted,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Text(
            sub,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: HK.muted, fontSize: 11.5),
          ),
          if (progress != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress!.clamp(0, 1),
                minHeight: 6,
                backgroundColor: HK.line,
                valueColor: const AlwaysStoppedAnimation<Color>(HK.accent),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
