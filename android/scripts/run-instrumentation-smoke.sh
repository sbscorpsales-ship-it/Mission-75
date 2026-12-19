#!/usr/bin/env bash
set -euo pipefail

REPORT_DIR="android/app/build/outputs/androidTest-results/direct"
mkdir -p "$REPORT_DIR"

for attempt in $(seq 1 180); do
  adb wait-for-device >/dev/null 2>&1 || true
  boot_completed="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r\n' || true)"
  package_service="$(adb shell service check package 2>&1 || true)"
  activity_service="$(adb shell service check activity 2>&1 || true)"
  settings_service="$(adb shell service check settings 2>&1 || true)"
  media_ready="$(adb shell mkdir -p /sdcard/Android/media/com.paramitsolutions.gativx 2>&1 \
    && adb shell touch /sdcard/Android/media/com.paramitsolutions.gativx/.gativx-ci-probe 2>&1 \
    && adb shell rm /sdcard/Android/media/com.paramitsolutions.gativx/.gativx-ci-probe 2>&1 \
    && echo ready || true)"

  if [ "$boot_completed" = "1" ] \
    && echo "$package_service" | grep -q found \
    && echo "$activity_service" | grep -q found \
    && echo "$settings_service" | grep -q found \
    && echo "$media_ready" | grep -q ready \
    && adb shell cmd package list packages >/dev/null 2>&1; then
    echo "Android boot completed, framework services and external test storage ready"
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

gradle -p android :app:installDebug :app:installDebugAndroidTest

# Pre-warm ART compilation and let background boot services settle on software-emulated TCG runners.
adb shell cmd package compile -m quicken -f com.paramitsolutions.gativx >/dev/null 2>&1 || true
adb shell am start -W -n com.paramitsolutions.gativx/.MainActivity >/dev/null 2>&1 || true
sleep 4
adb shell am force-stop com.paramitsolutions.gativx >/dev/null 2>&1 || true

adb logcat -c
test_output="$REPORT_DIR/GativxLaunchSmokeTest.txt"

run_instrument() {
  set +e
  adb shell am instrument -r -w \
    -e class com.paramitsolutions.gativx.GativxLaunchSmokeTest \
    com.paramitsolutions.gativx.test/androidx.test.runner.AndroidJUnitRunner \
    2>&1 | tee "$test_output"
  test_rc=${PIPESTATUS[0]}
  set -e
}

run_instrument

if { [ "$test_rc" -ne 0 ] || ! grep -Eq 'OK \([1-9][0-9]* test(s)?\)' "$test_output"; } \
  && grep -q "shortMsg=Process crashed." "$test_output"; then
  echo "Detected cold emulator process-startup ANR/crash; waiting briefly and retrying instrumentation once."
  sleep 8
  adb shell am force-stop com.paramitsolutions.gativx >/dev/null 2>&1 || true
  adb logcat -c
  run_instrument
fi

if [ "$test_rc" -ne 0 ] || ! grep -Eq 'OK \([1-9][0-9]* test(s)?\)' "$test_output"; then
  echo "Instrumentation did not report a successful AndroidJUnitRunner result."
  adb logcat -d -v threadtime > "$REPORT_DIR/logcat.txt" || true
  grep -E "FATAL EXCEPTION|AndroidRuntime|Process:|Instrumentation|SecurityException|Permission Denial|am_crash|crash_dump|tombstoned" "$REPORT_DIR/logcat.txt" | tail -n 300 || true
  exit 1
fi

echo "PASS: AndroidJUnitRunner completed the GATIVX launch/navigation instrumentation test."
