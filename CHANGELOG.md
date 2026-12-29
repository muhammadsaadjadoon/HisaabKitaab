# Changelog

## 7.2.0: Profile & Settings polish, back-navigation fix, minor-issue sweep

- Fixed back navigation everywhere: the app now keeps a real navigation
  history, so the back button and swipe/predictive back gesture return to
  the page you came from (About → Settings, Settings → its origin section,
  entry editor → its origin, month detail → Monthly Records). Back closes
  the drawer first when it is open, goes Home from other tabs, and exits
  from Home. Predictive back is enabled in the manifest.
- Profile redesigned premium: deep-green hero header with ringed photo,
  role chip, city/family chips and record/month stats, unsaved-changes
  indicator, safer photo picking. All profile fields unchanged.
- Settings redesigned premium: grouped sections with icons (Preferences,
  Privacy & Display, Notifications & Safety, Export, Data & Backup, About),
  selection sheets for currency/date format/week start, and a polished
  About page with feature list. Every existing setting and export kept;
  no budget/income fields.
- Minor-issue sweep across the whole app, including: dark-mode toggle now
  applies immediately; hide-amounts now also covers calendar day totals
  and weekly report labels; stale version text corrected (single version
  constant); calendar no longer shows a selected day from another month;
  records category filter can no longer crash after data is cleared;
  amounts accept grouped numbers like 1,500; editing an old entry never
  silently changes its category/method and type switching remembers
  selections; backup restore never drops you into onboarding; duplicate
  record ids in old backups are repaired and string numbers accepted;
  digit grouping rounds correctly (999.999 → 1,000); notification
  permission is requested when the summary toggle is turned on; exports
  on Android 9 and below go to the real Downloads folder or fall back to
  sharing; CSV opens correctly in Excel (UTF-8 BOM); overflow and
  dark-mode contrast guards on several screens; month tabs scroll the
  selected month into view; Add Entry button no longer covers Profile /
  Settings / About.
- Data migration, JSON backup format, categories and optional item detail
  unchanged and fully compatible. Dashboard, bottom bar, calendar,
  records, reports and savings designs unchanged.

## 7.1.0: Premium bottom bar, full categories, optional detail

- Redesigned bottom navigation as a custom premium floating bar: rounded
  elevated surface, animated deep-green pill gliding behind the selected
  tab, filled icon with white label when selected, outlined icon otherwise.
  Same five tabs: Home, Calendar, Records, Reports, Savings.
- Greatly expanded entry categories, each separately selectable: grocery
  and food items, house rent, electricity / gas / water / internet bills,
  mobile recharge, transport, fuel, vehicle maintenance, medical,
  pharmacy, education, school fees, books & stationery, clothing, dining
  out, tea & snacks, household items, furniture, appliances, home
  maintenance, cleaning, personal care, entertainment, charity, zakat,
  gifts, guests, loan payment, installment, committee, insurance,
  children, travel and more; income now also includes freelance, gift
  received, loan received, rent received, refund and bonus. All previous
  category names are kept, so existing records and backups are unaffected.
- Category picker is now a searchable bottom sheet, easy to use with the
  longer list.
- Item detail is optional when adding an entry: only amount, category and
  date are required. Entries without a detail show their category name.
- Everything else unchanged: dashboard, calendar, records, reports,
  savings, data migration, JSON backup format and exports.

## 7.0.0: Flutter rebuild

- Complete rebuild of Hisaab Kitaab in Flutter (previously a WebView app).
- Premium dashboard: greeting, dark-green gradient balance panel with
  month-health status, month tabs, money overview cards, monthly snapshot
  metrics and clean recent activity with entrance animations.
- Real-app bottom navigation bar with five destinations (Home, Calendar,
  Records, Reports, Savings), Material 3 indicator pill, safe-area handling
  and smooth tab switching; header with logo and name at the left, bell and
  hamburger at the right, drawer opening from the right.
- Full feature parity with v6.0: onboarding, transactions grouped by date,
  monthly records and month detail, calendar, table view, reports with
  category chart, savings with destinations and goal, profile with photo,
  settings (date format, week start, privacy hide-amounts, dark mode),
  PDF / Excel / CSV exports, JSON backup export and import, delete-all.
- Month-end summary via the header bell and a local notification.
- Same package id (`com.saadjadoon.gharhisab`) and same signing key as
  v1 to v6, so it installs as an update over the previous app.
- Automatic data migration: first launch imports all records, profile and
  settings stored by the previous app; old JSON backups import unchanged.
- Targets Android 16 (API 36); minimum Android 7.0 (API 24).
- No sample or placeholder data anywhere: a fresh install starts empty.

## 6.0.0

- Fixed entry deletion (custom in-app confirmation dialog).
- Premium dashboard redesign with month-health status and snapshot metrics.
- Settings: date format, week start and privacy hide-amounts options.
- Data mirrored into native storage so records and onboarding survive
  WebView storage clears.

## 5.0.0

- Real-app back behaviour: sections return to the dashboard, the editor
  returns to where it was opened from, dashboard back exits.

## 4.0.0

- Final header layout (logo and name left, bell and hamburger right,
  right-side drawer), records grouped by date, no back arrows.

## 3.0.0

- House icon, monthly records, profile photo, real PDF and Excel exports.

## 2.0.0

- Renamed to Hisaab Kitaab, all-English professional UI, first-launch
  onboarding, full-page add-entry screen.

## 1.0.0

- First release as GharHisab Pro: income, expenses, savings and deductions
  with month tabs, calendar, table view and month-end summary.
