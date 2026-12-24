#!/usr/bin/env bash
# Installs the release APK on the CI emulator, drives the main screens through
# Android's accessibility tree (uiautomator) and saves screenshots + logcat.
set -u
APK="$1"; OUT="$2"
mkdir -p "$OUT"
PKG=com.devicetrust.devicetrust
FAIL=0

STEP=0
shot() { adb exec-out screencap -p > "$OUT/$1.png"; echo "screenshot: $1" | tee -a "$OUT/steps.txt"; }
log() { echo "$*" | tee -a "$OUT/steps.txt"; }

# Emulator system apps sometimes show "X isn't responding" dialogs. If it is another
# app (e.g. Pixel Launcher) press "Close app"; if it is ours press "Wait".
dismiss_system_dialogs() {
  if grep -q "isn't responding" "$OUT/ui.xml" 2>/dev/null; then
    local xy
    xy=$(python3 - "$OUT/ui.xml" <<'PY'
import re, sys, xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot()
for n in root.iter('node'):
    t = (n.get('text') or '').strip().lower()
    ours = 'devicetrust' in open(sys.argv[1]).read().lower().split("isn't responding")[0][-200:]
    if t == ('wait' if ours else 'close app'):
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', n.get('bounds')))
        print((x1 + x2) // 2, (y1 + y2) // 2)
        break
PY
)
    [ -n "$xy" ] && adb shell input tap $xy && log "dismissed a system 'isn't responding' dialog" && sleep 2
  fi
}

# tap_text "label" : find a node whose text/content-desc contains label and tap its centre.
tap_text() {
  local label="$1"
  for i in $(seq 1 30); do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb pull /sdcard/ui.xml "$OUT/ui.xml" >/dev/null 2>&1
    dismiss_system_dialogs
    local xy
    xy=$(python3 - "$OUT/ui.xml" "$label" <<'PY'
import re, sys, xml.etree.ElementTree as ET
try:
    root = ET.parse(sys.argv[1]).getroot()
except Exception:
    sys.exit(0)
want = sys.argv[2].lower()
best = None
for n in root.iter('node'):
    txt = ((n.get('text') or '') + ' ' + (n.get('content-desc') or '') + ' ' + (n.get('hint') or '')).lower()
    if want in txt:
        m = re.findall(r'\d+', n.get('bounds') or '')
        if len(m) == 4:
            x1, y1, x2, y2 = map(int, m)
            area = (x2 - x1) * (y2 - y1)
            if area > 0 and (best is None or area < best[0]):
                best = (area, (x1 + x2) // 2, (y1 + y2) // 2)
if best:
    print(best[1], best[2])
PY
)
    if [ -n "$xy" ]; then adb shell input tap $xy; log "tapped '$label' at $xy"; sleep 2; return 0; fi
    sleep 1
  done
  STEP=$((STEP+1)); cp "$OUT/ui.xml" "$OUT/fail_${STEP}_ui.xml"; shot "fail_${STEP}_tap"
  log "::error::Could not find '$label' on screen"; FAIL=1; return 1
}

# tap_field N : tap the Nth (0-based) text input box on screen.
tap_field() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb pull /sdcard/ui.xml "$OUT/ui.xml" >/dev/null 2>&1
  local xy
  xy=$(python3 - "$OUT/ui.xml" "$1" <<'PY'
import re, sys, xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot()
f = [n for n in root.iter('node') if 'EditText' in (n.get('class') or '')]
i = int(sys.argv[2])
if len(f) > i:
    x1, y1, x2, y2 = map(int, re.findall(r'\d+', f[i].get('bounds')))
    print((x1 + x2) // 2, (y1 + y2) // 2)
PY
)
  if [ -n "$xy" ]; then adb shell input tap $xy; log "tapped input field $1 at $xy"; sleep 1; return 0; fi
  log "::error::input field $1 not found"; FAIL=1; return 1
}

# tap_exact "label" : tap the node whose text/content-desc is exactly label.
tap_exact() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb pull /sdcard/ui.xml "$OUT/ui.xml" >/dev/null 2>&1
  local xy
  xy=$(python3 - "$OUT/ui.xml" "$1" <<'PY'
import re, sys, xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot()
want = sys.argv[2].strip().lower()
for n in root.iter('node'):
    vals = [(n.get('text') or '').strip().lower(), (n.get('content-desc') or '').strip().lower()]
    if want in vals:
        x1, y1, x2, y2 = map(int, re.findall(r'\d+', n.get('bounds')))
        if x2 > x1:
            print((x1 + x2) // 2, (y1 + y2) // 2); break
PY
)
  if [ -n "$xy" ]; then adb shell input tap $xy; log "tapped exactly '$1' at $xy"; sleep 2; return 0; fi
  tap_text "$1"
}

# Close the on-screen keyboard only if it is showing (Back would otherwise leave the app).
hide_kb() {
  if adb shell dumpsys input_method | grep -q "mInputShown=true"; then adb shell input keyevent KEYCODE_BACK; sleep 1; fi
}

wait_for() {
  local label="$1"
  for i in $(seq 1 40); do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb pull /sdcard/ui.xml "$OUT/ui.xml" >/dev/null 2>&1
    dismiss_system_dialogs
    if grep -qi -- "$label" "$OUT/ui.xml"; then log "found '$label'"; return 0; fi
    sleep 1
  done
  STEP=$((STEP+1)); cp "$OUT/ui.xml" "$OUT/fail_${STEP}_ui.xml"; shot "fail_${STEP}_wait"
  log "::error::'$label' never appeared"; FAIL=1; return 1
}

# Let the freshly booted emulator settle before starting.
adb wait-for-device; sleep 30
adb logcat -c
# The emulator's launcher keeps freezing on slow CI machines; it is not needed
# for this test, so switch it off and hide system error dialogs.
adb shell settings put global hide_error_dialogs 1 || true
adb shell pm disable-user --user 0 com.google.android.apps.nexuslauncher >/dev/null 2>&1 || true
adb install -r "$APK" || { echo "::error::install failed"; exit 1; }
log "device: $(adb shell wm size) $(adb shell wm density)"
# Airplane mode ON: prove the demo works with no network at all.
adb shell cmd connectivity airplane-mode enable 2>/dev/null || adb shell settings put global airplane_mode_on 1
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null
sleep 6
shot 01_splash_or_onboarding
wait_for "Discover Trusted Phones" && shot 02_onboarding
tap_text "Skip"
wait_for "Welcome Back" && shot 03_login
cp "$OUT/ui.xml" "$OUT/login_ui.xml"
# Sign in like a normal user: type email and password.
tap_field 0; adb shell input text "ahmed.khan@devicetrust.pk"; sleep 1
tap_field 1; adb shell input text "ahmed1234"; sleep 1
hide_kb
shot 03b_login_filled
tap_exact "Log In"
sleep 3
# Nothing else can work without signing in: stop early instead of running into the job timeout.
wait_for "Find Your Next Phone" || { adb logcat -d > "$OUT/logcat.txt"; echo "::error::login failed"; exit 1; }
wait_for "Find Your Next Phone" && sleep 3 && shot 04_home
adb shell input swipe 540 1900 540 700 600; sleep 2; shot 04b_home_categories
adb shell input swipe 540 1900 540 600 600; sleep 2; shot 04c_home_latest
tap_text "Explore"
wait_for "items found" && sleep 3 && shot 05_explore
tap_text "Tablets"
wait_for "tablets found" && sleep 3 && shot 05b_tablets
tap_text "Smartwatches"
wait_for "watches found" && sleep 3 && shot 05c_smartwatches
# The category chips scroll sideways: bring "Keypad phones" on screen first.
adb shell input swipe 900 505 150 505 500; sleep 1
tap_text "Keypad phones"
wait_for "phones found" && sleep 3 && shot 05d_keypad
adb shell input swipe 150 505 1000 505 500; sleep 1
tap_text "All"
wait_for "items found"
tap_text "Search brand"; adb shell input text "iphone%s14"; sleep 2
hide_kb
wait_for "1 item found" && sleep 2
tap_text "iPhone 14 Pro"
wait_for "Request to Buy" && sleep 3 && shot 06_listing_detail
tap_text "Back"
wait_for "found"
tap_text "Check IMEI"
wait_for "Try an example" && shot 07_imei_screen
tap_text "Reported stolen"
wait_for "Reported Stolen" && sleep 1 && shot 08_imei_stolen_result
adb shell input swipe 540 1900 540 600 600; sleep 2; shot 08b_imei_stolen_case
adb shell input swipe 540 1900 540 600 600; sleep 2; shot 08c_imei_stolen_advice
adb shell input swipe 540 600 540 1900 400; adb shell input swipe 540 600 540 1900 400; adb shell input swipe 540 600 540 1900 400; sleep 1
tap_text "Sell"
wait_for "Register a new phone" && shot 09_sell
tap_text "Profile"
wait_for "My activity" && shot 10_profile

# ---- Screen tour for the project report (does not affect the pass/fail result) ----
CORE_FAIL=$FAIL
tap_text "My devices"
wait_for "Register device" && sleep 1 && shot 11_my_devices
tap_text "Samsung Galaxy S22"
wait_for "Ownership history" && sleep 1 && shot 12_device_detail
tap_exact "Report stolen"
wait_for "Your details" && sleep 1 && shot 13a_report_step1_you
tap_field 1; adb shell input text "35202-1234567-1"; sleep 1; hide_kb
tap_exact "Next"
wait_for "Which item was stolen" && sleep 1 && shot 13b_report_step2_item
tap_exact "Next"
wait_for "What happened?" && sleep 1 && shot 13c_report_step3_incident
tap_exact "Snatched"
tap_field 1; adb shell input text "Saddar"; sleep 1; hide_kb
tap_field 2; adb shell input text "FIR-245/26"; sleep 1; hide_kb
tap_exact "Next"
wait_for "Check and submit" && sleep 1 && shot 13d_report_step4_review
tap_exact "Submit report"
wait_for "Submit this report" && sleep 1 && shot 13e_report_confirm
tap_exact "Submit"
wait_for "Your case number" && sleep 1 && shot 13f_report_submitted
tap_exact "View report"
wait_for "Report Details" && sleep 1 && shot 13g_report_detail
adb shell input swipe 540 1900 540 600 600; sleep 2; shot 13h_report_detail_more
tap_text "Back"; sleep 1; tap_text "Back"; sleep 1; tap_text "Back"
wait_for "My activity"
tap_text "Purchase requests"
wait_for "Buying" && sleep 1 && shot 14_purchase_requests
tap_text "Back"
tap_text "Sell"
tap_text "Register a new phone"
wait_for "Dual SIM" && sleep 1 && shot 15_register_device
tap_text "Back"
tap_text "Explore"
wait_for "found"
tap_text "Filters"
sleep 2 && shot 16_filters
adb shell input keyevent KEYCODE_BACK; sleep 2
tap_text "iPhone 14 Pro"
tap_text "Request to Buy"
wait_for "Send request" && sleep 1 && shot 17_request_to_buy
tap_text "Send request"
wait_for "Open transfer" && sleep 4 && shot 18_request_accepted
tap_text "Open transfer"
wait_for "Your confirmation needed" && sleep 1 && shot 19_transfers
tap_text "Your confirmation needed"
wait_for "Confirm transfer" && sleep 1 && shot 20_transfer_detail
tap_text "Confirm transfer"
wait_for "I confirm" && sleep 1 && shot 21_confirm_dialog
tap_text "I confirm"
wait_for "View my device" && sleep 4 && shot 22_transfer_completed
tap_text "Back"; sleep 1; tap_text "Back"; sleep 1; tap_text "Back"; sleep 1
tap_text "Check IMEI"
tap_text "Registered"
wait_for "Registry" && sleep 2 && shot 23_imei_registered
tap_text "Home"
tap_text "Notifications"
wait_for "Mark all read" && sleep 1 && shot 24_notifications
tap_text "Back"
tap_text "Check IMEI"
adb shell input swipe 540 700 540 1900 400; sleep 1
tap_text "Not found"
wait_for "Not Found" && adb shell input swipe 540 1900 540 700 600; sleep 2; shot 25_imei_not_found_options
adb shell input swipe 540 1900 540 700 600; sleep 2; shot 25b_recent_checks
adb shell input swipe 540 700 540 1900 400; adb shell input swipe 540 700 540 1900 400; sleep 1
tap_text "Stolen laptop"
wait_for "Reported Stolen" && adb shell input swipe 540 1900 540 700 600; sleep 2; shot 26_serial_stolen_laptop
tap_text "Profile"
tap_text "Stolen reports"
wait_for "Case DT-" && sleep 1 && shot 27_my_reports
FAIL=$CORE_FAIL

adb logcat -d > "$OUT/logcat.txt"
if grep -E "FATAL EXCEPTION|E/flutter" "$OUT/logcat.txt" | grep -v "^--" > "$OUT/errors.txt"; then
  echo "::error::Crash or Flutter error in logcat"; cat "$OUT/errors.txt" | head -40; FAIL=1
fi
if ! adb shell pidof $PKG >/dev/null; then echo "::error::App is not running at the end"; FAIL=1; fi
echo "smoke result: FAIL=$FAIL"
exit $FAIL
