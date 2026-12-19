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
  # Preserve emulator state around startup failures. These diagnostics are
  # best-effort because some Android images restrict access to ANR trace files.
  adb logcat -d -v threadtime > "$REPORT_DIR/logcat.txt" || true
  adb shell dumpsys activity lastanr > "$REPORT_DIR/last-anr.txt" 2>&1 || true
  adb shell dumpsys activity processes > "$REPORT_DIR/activity-processes.txt" 2>&1 || true
  adb shell ps -A -T > "$REPORT_DIR/process-threads.txt" 2>&1 || true
  # Android 15+ writes timestamped ANR files instead of a stable traces.txt.
  # Capture the actual files so app-startup ANRs retain the main-thread stack.
  adb shell 'for f in /data/anr/anr_* /data/anr/traces.txt; do
    [ -f "$f" ] || continue
    echo "===== $f ====="
    cat "$f"
  done' > "$REPORT_DIR/anr-traces.txt" 2>&1 || true
  adb shell 'ls -lt /data/anr' > "$REPORT_DIR/anr-directory.txt" 2>&1 || true
  # On Android 15+ shell cannot read /data/anr directly. A bugreport is the
  # supported diagnostic export and can include the system-captured ANR traces.
  timeout 180 adb bugreport "$REPORT_DIR/bugreport.zip" > "$REPORT_DIR/bugreport-command.txt" 2>&1 || true
  adb shell dumpsys dropbox --print data_app_anr > "$REPORT_DIR/dropbox-data-app-anr.txt" 2>&1 || true
  adb shell dumpsys dropbox --print system_app_anr > "$REPORT_DIR/dropbox-system-app-anr.txt" 2>&1 || true
  grep -E "FATAL EXCEPTION|AndroidRuntime|Process:|Instrumentation|SecurityException|Permission Denial|am_anr|am_crash|ANR in|crash_dump|tombstoned" "$REPORT_DIR/logcat.txt" | tail -n 500 || true
  exit 1
fi

echo "PASS: AndroidJUnitRunner completed the GATIVX launch/navigation instrumentation test."
