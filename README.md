# دخل‌وخرج — Flutter expense tracker

Persian-first offline expense tracker for iOS and Android.

## Features in this starter
- Local SQLite database
- Expense entry, deletion, category selection, notes
- Daily/monthly totals and recent expenses
- Custom categories
- Debts and receivables, balances aggregated by person and type
- Partial settlements and remaining balance
- CSV export through the native share sheet
- Daily local reminder at 20:00
- Persian RTL interface and Jalali + Gregorian date display

## Run
Install Flutter stable and run `flutter doctor`.
From this folder:
```bash
flutter create . --platforms=android,ios
flutter pub get
flutter run
```

Android release: `flutter build apk --release`
iOS release: requires macOS and Xcode; open `ios/Runner.xcworkspace`, set Bundle Identifier and signing team, then Archive.

## Important
This is source code for an MVP, not a signed APK/IPA. Financial data is stored locally on the device. There is no cloud sync, account login, or backup/restore yet. Currency is currently labelled toman. Test notification permission and scheduled delivery on real devices before release.
