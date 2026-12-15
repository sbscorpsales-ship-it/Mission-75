#!/usr/bin/env bash
set -euo pipefail

REPORT_DIR="android/app/build/outputs/androidTest-results/direct"
mkdir -p "$REPORT_DIR"

gradle -p android :app:installDebug :app:installDebugAndroidTest
adb logcat -c
test_output="$REPORT_DIR/GativxLaunchSmokeTest.txt"

set +e
adb shell am instrument -r -w \
  -e class com.paramitsolutions.gativx.GativxLaunchSmokeTest \
  com.paramitsolutions.gativx.test/androidx.test.runner.AndroidJUnitRunner \
  2>&1 | tee "$test_output"
test_rc=${PIPESTATUS[0]}
set -e

if [ "$test_rc" -ne 0 ] || ! grep -Eq 'OK \\([1-9][0-9]* test(s)?\\)' "$test_output"; then
  echo "Instrumentation did not report a successful AndroidJUnitRunner result."
  adb logcat -d -v threadtime > "$REPORT_DIR/logcat.txt" || true
  grep -E "FATAL EXCEPTION|AndroidRuntime|Process:|Instrumentation|SecurityException|Permission Denial|am_crash|crash_dump|tombstoned" "$REPORT_DIR/logcat.txt" | tail -n 300 || true
  exit 1
fi

echo "PASS: AndroidJUnitRunner completed the GATIVX launch/navigation instrumentation test."
