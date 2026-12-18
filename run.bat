@echo off
REM ClassTrack: one-command local run (free, no Blaze plan, no Firebase login).
REM Starts the Firebase Emulator Suite (Auth + Firestore + Cloud Functions)
REM in its own window, then runs the app in Chrome connected to it.
REM Needs: Flutter, Node.js 20+, Java 21+. See README "Run locally".
setlocal
cd /d "%~dp0"

where flutter >nul 2>&1
if errorlevel 1 (
  if exist "C:\flutter\bin\flutter.bat" (set "PATH=C:\flutter\bin;%PATH%") else (
    echo [X] Flutter not found. Install it and add flutter\bin to PATH.& pause & exit /b 1)
)
where node >nul 2>&1 || (echo [X] Node.js not found. Install Node.js 20 or newer.& pause & exit /b 1)
where java >nul 2>&1
if errorlevel 1 (
  if exist "C:\Program Files\Android\Android Studio\jbr\bin\java.exe" (
    set "JAVA_HOME=C:\Program Files\Android\Android Studio\jbr"
    set "PATH=C:\Program Files\Android\Android Studio\jbr\bin;%PATH%"
  ) else (
    echo [X] Java not found. Install Java 21 or newer ^(e.g. Temurin 21^).& pause & exit /b 1)
)
where firebase >nul 2>&1 || (echo Installing Firebase CLI... & call npm install -g firebase-tools)

if not exist "functions\node_modules" (echo Installing Cloud Functions packages... & call npm --prefix functions install)

set "IMPORT="
if exist "emulator-data\firebase-export-metadata.json" set "IMPORT=--import=emulator-data"
echo Starting Firebase emulators in a new window...
start "ClassTrack - Firebase Emulators" cmd /k firebase emulators:start --project demo-classtrack %IMPORT% --export-on-exit=emulator-data

echo.
echo ClassTrack on a phone: connect it to the same Wi-Fi and type this IP in the app:
powershell -NoProfile -Command "(Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq 'Up' }).IPv4Address.IPAddress"
echo.

call flutter pub get
call flutter run -d chrome --dart-define=USE_EMULATOR=true
