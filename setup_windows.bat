@echo off
setlocal
echo ==========================================
echo Pocket Expense - Windows setup
echo ==========================================
where flutter >nul 2>nul
if errorlevel 1 (
  echo Flutter was not found in PATH.
  echo Install Flutter and add its bin folder to PATH first.
  pause
  exit /b 1
)
echo Checking Flutter installation...
flutter doctor
echo.
echo Generating Android and iOS platform folders...
flutter create . --platforms=android,ios
if errorlevel 1 goto failed
echo.
echo Fetching packages...
flutter pub get
if errorlevel 1 goto failed
echo.
echo Setup complete. Connect an Android phone with USB debugging enabled,
echo or start an Android emulator, then run: flutter run
pause
exit /b 0
:failed
echo Setup failed. Read the error above and check Flutter doctor.
pause
exit /b 1
