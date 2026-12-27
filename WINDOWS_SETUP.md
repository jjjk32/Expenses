# Windows setup guide

## 1. Install Flutter
Follow the official Windows mobile installation guide:
https://docs.flutter.dev/get-started/install/windows/mobile

Add `flutter\bin` to your Windows PATH. Open a new PowerShell window and run:
```powershell
flutter doctor
```

## 2. Install Android Studio
Download Android Studio from https://developer.android.com/studio.
In SDK Manager, install the Android SDK platform and Android SDK Command-line Tools recommended by your installed Flutter version. In Device Manager, create an Android emulator if you do not have a physical Android phone.

Accept Android licenses:
```powershell
flutter doctor --android-licenses
```

## 3. Open this project
Extract `pocket_expense_flutter_source.zip` to a normal folder, for example:
`C:\Users\YOUR_USER\Projects\pocket_expense`

Open PowerShell in that folder and run:
```powershell
flutter doctor
flutter create . --platforms=android,ios
flutter pub get
```
You can also double-click `setup_windows.bat` after Flutter is correctly installed.

## 4. Run on Android
For a physical phone:
- Enable Developer options and USB debugging.
- Connect the phone with a data-capable USB cable.
- Approve the debugging prompt on the phone.
- Run:
```powershell
flutter devices
flutter run
```

For an emulator, start it from Android Studio Device Manager, then run `flutter run`.

## 5. Build an APK
```powershell
flutter build apk --release
```
The APK is normally written to:
`build\app\outputs\flutter-apk\app-release.apk`

## 6. iPhone build
A native iOS build/signing step requires macOS and Xcode. Windows can edit the shared Flutter/Dart source, but cannot produce a signed iOS IPA locally. Once you have access to a Mac:
```bash
flutter doctor
flutter pub get
flutter build ios
```
For installation on a personal iPhone, configure signing in Xcode with your Apple account and a unique Bundle Identifier. App Store distribution requires the appropriate Apple Developer membership.

## Troubleshooting
- If `flutter` is not recognized, fix PATH and reopen the terminal.
- If Android licenses are missing, run `flutter doctor --android-licenses`.
- If no device appears, run `flutter devices`, check USB debugging, or start an emulator.
- If a package reports Android SDK/Gradle requirements, follow the exact version guidance printed by Flutter/plugin tooling. Do not randomly downgrade Gradle or the Android SDK.

## Current app scope and known limitations
This is an initial source MVP. The current visible UI is Persian-first; the requested complete Persian/English language switch is the next implementation task. Records are local to the device; there is no cloud sync or automatic backup yet. Verify notification permission and scheduled reminders on real devices before relying on them.
