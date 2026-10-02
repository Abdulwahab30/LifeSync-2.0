# LifeSync

A personal expense journal and analytics app built with Flutter. Log what you spend, see where it goes, and get a daily nudge so you don't forget. All data stays on your device.

## Features

- **Expense journal** – amount, title, category, date (optional time), payment method, notes, and a recurring flag.
- **Search, filter and sort** – free-text search over title, category and notes; filter by period, category, payment method and amount range; sort by newest, oldest, highest or lowest amount.
- **Analytics** – totals for a chosen range, daily trend, category breakdown, weekday pattern, monthly totals, period-over-period comparison and per-category trends.
- **History** – month-by-month calendar view of past spending.
- **Categories** – nine defaults (Food, Transport, Shopping, Bills, Entertainment, Health, Education, Travel, Other); add, edit or delete your own with a custom icon and colour.
- **Daily reminders** – OS-scheduled local notifications (fire while the app is closed) on the weekdays and time you choose, with a selectable message. Tapping one opens *Add expense*. Permission is requested only when you turn reminders on.
- **Export / import** – export to CSV (for spreadsheets) or JSON (full backup); restore from a JSON backup.
- **Currencies** – PKR (default), USD, GBP, EUR, AED, SAR, INR.
- **Themes** – system, light or dark (dark by default).

## Tech stack

| Concern | Package |
|---|---|
| Framework | Flutter (Dart SDK `^3.13.1`) |
| Local database | `sqflite` (`lifesync.db`) |
| Settings | `shared_preferences` |
| Charts | `fl_chart` |
| Notifications | `flutter_local_notifications`, `timezone`, `flutter_timezone` |
| Export / import | `share_plus`, `file_picker`, `path_provider` |
| Formatting / ids / icons | `intl`, `uuid`, `lucide_icons_flutter` |

Targets: Android and iOS.

## Getting started

Prerequisites: a Flutter SDK matching the Dart constraint above, plus Android Studio / Xcode for device tooling.

```bash
flutter pub get
flutter run                       # on a connected device or emulator
flutter test                      # unit tests
flutter analyze                   # lints (flutter_lints)
flutter build apk --release       # Android release build
```

To regenerate launcher icons after changing `assets/logo with bg.png`:

```bash
dart run flutter_launcher_icons
```

## Project structure

```
lib/
  main.dart            App entry point
  core/                Theme (palette, glass surfaces) and formatting helpers
  data/
    models.dart        Expense, Category, Settings, currencies, enums
    repository.dart    SQLite access (expenses, categories)
    settings_store.dart  Settings persisted in shared_preferences
  domain/
    analytics.dart     Pure functions: periods, totals, comparisons, filtering
  services/
    reminders.dart     Scheduled local notifications
    data_transfer.dart CSV / JSON export and JSON import
  state/
    app_state.dart     App-wide state (AppScope)
  ui/                  Screens: shell (tab bar), home, expenses, expense form/detail,
                       analytics, charts, history, settings, onboarding, shared widgets
test/
  analytics_test.dart  Unit tests for the analytics layer
assets/                Logo and Inter font family
```

## Design notes

- **Money is stored as integers** in minor units (paisa/cents), so totals never accumulate floating-point error. Amounts are always positive.
- **Analytics are derived, never stored.** Every figure is computed from the raw expense list in `lib/domain/analytics.dart`, so edits and deletions are reflected everywhere automatically. The module is pure Dart and covered by unit tests.
- **Dates are calendar-day based** (`Period` is a half-open `[start, end)` range), which keeps day counts correct across DST changes.
- **Reminders use inexact alarms** to avoid the exact-alarm permission on Android, so a reminder may arrive a few minutes late while the device is dozing. See the `ponytail:` comment in `lib/services/reminders.dart` for the upgrade path.

## Data and privacy

Everything lives locally: expenses and categories in a SQLite database, preferences in shared preferences. There is no account, server or analytics. Data leaves the device only when you export it.

### Backup format

The JSON export is the full-fidelity backup:

```json
{
  "app": "LifeSync",
  "version": 1,
  "exportedAt": "2026-01-31T22:00:00.000",
  "currency": "PKR",
  "categories": [ { "id": "food", "name": "Food", "icon": "food", "color": 4291998844, "position": 0 } ],
  "expenses":   [ { "id": "…", "amount": 12500, "title": "Lunch", "category_id": "food", "occurred_at": 1769890000000, "…": "…" } ]
}
```

CSV columns: `Date, Time, Title, Category, Amount, Currency, Payment method, Recurring, Notes`.

## Version

`1.0.0+1` (see `pubspec.yaml`). The package is private (`publish_to: none`).
