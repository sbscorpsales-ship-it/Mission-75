#!/usr/bin/env bash
set -euo pipefail

SDK_ROOT="${ANDROID_HOME:-/usr/local/lib/android/sdk}"
REPORT_DIR="android/app/build/outputs/androidTest-results/direct"
mkdir -p "$REPORT_DIR"

for attempt in $(seq 1 180); do
  adb wait-for-device >/dev/null 2>&1 || true
  package_service="$(adb shell service check package 2>&1 || true)"
  activity_service="$(adb shell service check activity 2>&1 || true)"
  settings_service="$(adb shell service check settings 2>&1 || true)"
  media_ready="$(adb shell mkdir -p /sdcard/Android/media/com.paramitsolutions.gativx 2>&1 \
    && adb shell touch /sdcard/Android/media/com.paramitsolutions.gativx/.gativx-ci-probe 2>&1 \
    && adb shell rm /sdcard/Android/media/com.paramitsolutions.gativx/.gativx-ci-probe 2>&1 \
    && echo ready || true)"

  if echo "$package_service" | grep -q found \
    && echo "$activity_service" | grep -q found \
    && echo "$settings_service" | grep -q found \
    && echo "$media_ready" | grep -q ready \
    && adb shell cmd package list packages >/dev/null 2>&1; then
    echo "Android framework services and external test storage ready"
    break
  fi

  if [ "$attempt" -eq 180 ]; then
    echo "Android framework services or external test storage did not become ready"
    adb shell service check vold 2>&1 || true
    adb shell sm list-volumes all 2>&1 || true
    adb shell df -h /sdcard 2>&1 || true
    adb shell ls -ld /sdcard /sdcard/Android /sdcard/Android/media 2>&1 || true
    adb logcat -d -t 3000 | grep -E "SystemServer|PackageManager|ActivityManager|FATAL EXCEPTION|Watchdog" | tail -n 200 || true
    exit 1
  fi
  sleep 4
done

# Install both APKs, then invoke AndroidJUnitRunner through adb directly. This
# bypasses only the AGP UTP driver that previously crashed before starting any
# tests; the real instrumented Compose test still executes on the emulator.
gradle -p android :app:installDebug :app:installDebugAndroidTest
adb logcat -c
test_output="$REPORT_DIR/GativxLaunchSmokeTest.txt"
set +e
adb shell am instrument -w -r \
  -e class com.paramitsolutions.gativx.GativxLaunchSmokeTest \
  com.paramitsolutions.gativx.test/androidx.test.runner.AndroidJUnitRunner \
  2>&1 | tee "$test_output"
test_rc=${PIPESTATUS[0]}
set -e

if [ "$test_rc" -ne 0 ] || ! grep -Eq 'OK \([1-9][0-9]* test(s)?\)' "$test_output"; then
  echo "Instrumentation test did not complete successfully. Capturing emulator process diagnostics."
  adb logcat -d -v threadtime > "$REPORT_DIR/logcat.txt" || true
  grep -E "FATAL EXCEPTION|AndroidRuntime|Process:|Instrumentation|SecurityException|Permission Denial|am_crash|crash_dump|tombstoned" \
    "$REPORT_DIR/logcat.txt" | tail -n 400 || true
  adb shell service check activity 2>&1 || true
  adb shell service check package 2>&1 || true
  adb shell dumpsys activity processes 2>&1 | tail -n 120 || true
  exit 1
fi

echo "PASS: AndroidJUnitRunner completed the GATIVX launch/navigation instrumentation test."
