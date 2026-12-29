<div align="center">
  <img src="assets/icon_master.png" alt="Hisaab Kitaab app icon" width="86" />

  # Hisaab Kitaab
</div>

A household expense manager for Android, built with Flutter. Track income,
expenses, savings and deductions month by month, completely offline, with
all data stored only on your own phone. No account, no ads, no tracking.

**Developed by Muhammad Saad Jadoon**

## Features

- **Premium dashboard**: personal greeting, dark-green balance panel with a
  month-health status (Healthy month / On track / Watch spending / Needs
  attention), month tabs, money overview cards and monthly snapshot metrics
  (largest category, daily average, savings rate, month progress).
- **Five-tab bottom navigation**: Home, Calendar, Records, Reports, Savings,
  with a Material 3 indicator pill, plus a right-side drawer for
  Transactions, Table View, Monthly Records, Profile, Settings and About.
- **Entries**: income, expense, savings (with destination: bank account,
  committee, cash at home, mobile wallet) and deductions with a reason.
  Full-page editor, labelled Edit/Delete on every entry, in-app delete
  confirmation, success popup after saving.
- **Records**: grouped by date with per-day totals, search, type filter and
  category filter; monthly records with a per-month detail page; table view.
- **Calendar**: month grid with per-day income/expense amounts and the
  selected day's entries.
- **Reports**: category doughnut chart with legend, weekly spending bars,
  savings rate and daily average.
- **Savings**: total saved, savings goal with progress, totals by
  destination.
- **Month-end summary**: when a new month starts, the previous month's
  summary appears via the bell in the header and a local notification.
- **Profile**: name, role, mobile, email, family members, city and a
  profile photo.
- **Settings**: currency, date format, week start, privacy mode (hide
  amounts), calendar amounts, delete confirmation, dark mode, month-end
  notifications.
- **Exports & backup**: monthly statement as PDF, real Excel (.xlsx) and
  CSV; full JSON backup export and import. Exports are saved to the
  Downloads folder (with a share fallback).
- **Data migration**: updating over the previous (v6) app keeps every
  record: on first launch the app imports the old app's stored data
  automatically, and JSON backups from the old app import unchanged.

## Tech stack

- Flutter 3.38.10 (stable) / Dart 3.10.9
- Android: minSdk 24, targetSdk 36, compileSdk 36
- Gradle 8.14, Android Gradle Plugin 8.11.1, Kotlin 2.2.20, JDK 17
- Packages: `shared_preferences`, `image_picker`, `file_picker`
  (charts, PDF and Excel writers are implemented in-app, no extra packages)

## Getting started

Prerequisites: Flutter SDK (stable), Android SDK, JDK 17.

```bash
# 1. Get dependencies
flutter pub get

# 2. Run on a connected device or emulator (debug)
flutter run

# 3. Static analysis and tests
flutter analyze
flutter test

# 4. Build a release APK
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk

# 5. Build an Android App Bundle (for Google Play)
flutter build appbundle --release
# Output: build/app/outputs/bundle/release/app-release.aab
```

A ready-to-install signed release APK (version 7.2.0) is available on the
[Releases page](https://github.com/muhammadsaadjadoon/HisaabKitaab/releases).
Install it over the previous version of the app, do not uninstall first, so
your existing records are kept.

## Release signing

Release builds are signed with the developer's own keystore, which is
**never** committed to this repository. To build a signed release yourself:

1. Create `android/key.properties` (it is git-ignored):

   ```properties
   storePassword=<your keystore password>
   keyPassword=<your key password>
   keyAlias=<your key alias>
   storeFile=<absolute path to your .jks keystore file>
   ```

2. Run `flutter build apk --release`.

Without `android/key.properties`, release builds fall back to the debug
signing key so the project still builds for testing. Never commit your
keystore (`.jks`) or `key.properties` to GitHub: anyone with them could
publish updates as you.

## Project structure

```
lib/
  main.dart      App shell, header, drawer, bottom navigation, dashboard
  screens.dart   Calendar, Records, Table, Monthly Records, Reports,
                 Savings, Profile, Settings, About, entry editor, onboarding
  ui.dart        Design system (dark-green theme) and shared widgets
  data.dart      Data model, storage, old-app data migration
  exports.dart   CSV / Excel (.xlsx) / PDF / JSON export writers
test/
  data_test.dart Backup-format parsing, round-trip and export tests
  nav_test.dart  Navigation history and back-button behaviour tests
assets/
  icon_master.png  App icon master artwork
android/         Android project (applicationId com.saadjadoon.gharhisab)
screenshots/     App screenshots
```

## Data & privacy

Hisaab Kitaab is fully offline. Entries, profile and settings are stored
only in the app's private storage on the device. Nothing is uploaded
anywhere; the only way data leaves the phone is when you export a backup,
PDF, Excel or CSV file yourself.

## License

© 2026 Muhammad Saad Jadoon. All rights reserved. This project is not open source. No part of it may be copied, modified, distributed or used without prior written permission.
