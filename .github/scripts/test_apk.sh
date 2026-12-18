#!/usr/bin/env bash
# Installs the release APK on the running Android emulator and runs the
# integration test, both against the local Firebase emulators.
set -uo pipefail

report() { # level, title, file
  echo "::$1 title=$2::$(tail -50 "$3" | tr -d '\r' | sed 's/%/%25/g' | sed ':a;N;$!ba;s/\n/%0A/g')"
}

firebase emulators:start --project demo-classtrack > firebase.log 2>&1 &
for _ in $(seq 90); do grep -q "All emulators ready" firebase.log && break; sleep 2; done
grep -q "All emulators ready" firebase.log || { report error firebase firebase.log; exit 1; }

# 1) The exact APK people install: it must start and reach the login screen.
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb logcat -c
adb shell am start -n com.classtrack.classtrack/.MainActivity
ok=
for _ in $(seq 20); do
  sleep 3
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb shell cat /sdcard/ui.xml > ui.xml 2> /dev/null
  grep -q "Welcome back" ui.xml && { ok=1; break; }
done
if [ -z "$ok" ]; then
  report error "release APK screen" ui.xml
  adb logcat -d | grep -E "flutter|AndroidRuntime|Firebase" > logcat.log
  report error "release APK log" logcat.log
  exit 1
fi
echo "::notice title=release APK::started and reached the login screen"
adb uninstall com.classtrack.classtrack

# 2) Register, create a class, join, start a session, punch in.
if flutter test integration_test --dart-define=USE_EMULATOR=true > it.log 2>&1; then
  echo "::notice title=integration test::passed"
else
  adb logcat -d | grep -iE "Cloud Function|Firebase call|FirebaseFunctions|FATAL|cleartext" | cut -c1-400 > logcat.log
  report error "app log" logcat.log
  grep -E "failed:|Exception|Expected|Actual|_test.dart" it.log | cut -c1-400 > it_short.log
  report error "integration test" it_short.log
  sed 's/\x1b\[[0-9;]*m//g' firebase.log | grep -E "execution|Finished|ERROR|rror:" | cut -c1-900 > fn.log
  report error functions fn.log
  exit 1
fi
