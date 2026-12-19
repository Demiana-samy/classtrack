@echo off
REM ClassTrack: one-command run in Chrome. The data is online (Firebase), so this
REM needs only Flutter and an internet connection.
setlocal
cd /d "%~dp0"

where flutter >nul 2>&1
if errorlevel 1 (
  if exist "C:\flutter\bin\flutter.bat" (set "PATH=C:\flutter\bin;%PATH%") else (
    echo [X] Flutter not found. Install it and add flutter\bin to PATH.& pause & exit /b 1)
)

call flutter pub get
call flutter run -d chrome
