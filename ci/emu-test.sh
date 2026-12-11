#!/bin/bash
# اختبار حقيقي: بيفشل لو التطبيق وقع، أو التحديث التلقائي ماحصلش، أو زرار GET ماوصلش لشاشة التسطيب
set -x
APK=app_build/build/app/outputs/flutter-apk/app-release.apk
PKG=com.shabana.shabana_store
REPO=ahmedadelshbana/Shabana-Store
FAIL=0
fail() { echo "::error::$1"; FAIL=$((FAIL+1)); }
mkdir -p shots
read W H < <(adb shell wm size | tail -1 | sed 's/.*: //; s/x/ /')
export SCREEN_H=$H
n=0
shot() { sleep "${2:-3}"; n=$((n+1)); adb exec-out screencap -p > "shots/$(printf %02d $n)-$1.png"; }
ver() { adb shell dumpsys package $1 | grep -m1 -o "versionCode=[0-9]*" | cut -d= -f2; }
navY=$((H - 150))
tab() { adb shell input tap $(( W * (2*$1+1) / 8 )) $navY; }
tapText() {
  adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1
  adb shell cat /sdcard/u.xml > u.xml
  python3 - "$1" <<'PY'
import re,sys,subprocess,html,os
t=sys.argv[1]; x=open('u.xml',encoding='utf-8',errors='ignore').read()
H=int(os.environ.get('SCREEN_H','2400'))
for m in re.finditer(r'<node [^>]*>', x):
    n=m.group(0)
    lab=html.unescape(re.search(r'text="([^"]*)"',n).group(1)+'\n'+re.search(r'content-desc="([^"]*)"',n).group(1))
    if any(l.strip()==t for l in lab.split('\n')):
        b=list(map(int,re.findall(r'\d+',re.search(r'bounds="([^"]*)"',n).group(1))))
        cy=(b[1]+b[3])//2
        if cy > H-280 or cy < 160: continue
        open('lasttap','w').write(f"{b[2]} {(b[1]+b[3])//2}")
        print('tap',t,b); subprocess.run(['adb','shell','input','tap',str((b[0]+b[2])//2),str((b[1]+b[3])//2)]); sys.exit(0)
print('NOT FOUND',t); sys.exit(1)
PY
}

adb shell settings put global hide_error_dialogs 1
sleep 20
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS
adb install -r -g "$APK" || fail "store install failed"
adb shell appops set $PKG REQUEST_INSTALL_PACKAGES allow

# نسخة قديمة من Radio "متسطبة من المتجر": تاني أحدث إصدار موجود
OLD=$(curl -sL "https://github.com/$REPO/releases/download/index/index.json" | python3 -c "
import json,sys
tags=sorted([int(r['tag_name'].split('-')[1]) for r in json.load(sys.stdin) if r['tag_name'].startswith('radio-')],reverse=True)
print(tags[1] if len(tags)>1 else '')")
echo "old radio build: $OLD"
if [ -n "$OLD" ]; then
  curl -sfL -o radio-old.apk "https://github.com/$REPO/releases/download/radio-$OLD/radio.apk" && adb install -r -i $PKG radio-old.apk
fi
RB=$(ver com.shabana.shabana_radio); echo "radio before: $RB"

adb shell cmd uimode night no
adb logcat -c
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS
adb shell am start -n $PKG/.MainActivity

# ===== اختبار الزحمة: تحديث تلقائي + ضغط مرتين على تحديث وتثبيت في نفس الوقت =====
sleep 9
tab 1; sleep 2
tapText "UPDATE"; tapText "UPDATE"
tapText "GET"; sleep 1; tapText "GET"
# شاشة تثبيت Playbox: نوافق عليها
for i in $(seq 1 60); do
  adb logcat -d | grep -q "CONFIRM_INSTALL" && break; sleep 3
done
sleep 2
tapText "Install" || tapText "INSTALL" || fail "system install dialog not found"
for i in $(seq 1 40); do
  pv=$(ver com.shabana.shabana_playbox); rv=$(ver com.shabana.shabana_radio)
  [ -n "$pv" ] && [ -n "$rv" ] && [ "$rv" -gt "${RB:-0}" ] && break; sleep 3
done
adb logcat -d -s ShabanaStore:I | tail -25
SR=$(adb logcat -d -s ShabanaStore:I | grep -c "started radio")
SP=$(adb logcat -d -s ShabanaStore:I | grep -c "started playbox")
echo "downloads started: radio=$SR playbox=$SP"
[ "$SR" = "1" ] || fail "Radio was downloaded $SR times (expected 1)"
[ "$SP" = "1" ] || fail "Playbox was downloaded $SP times (expected 1)"
[ -n "$(ver com.shabana.shabana_playbox)" ] || fail "Playbox was not installed"
RA=$(ver com.shabana.shabana_radio)
[ -n "$RA" ] && [ "$RA" -gt "${RB:-0}" ] || fail "Radio was not updated ($RB -> $RA)"
adb shell am start -n $PKG/.MainActivity; sleep 3
tab 2; shot downloads-busy 2
tab 0; sleep 2
shot discover-light 12
adb shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/4)) 500
shot discover-scrolled 2
tapText "Radio & Quran" && shot category 3 && adb shell input keyevent KEYCODE_BACK
adb shell input swipe $((W/2)) $((H/4)) $((W/2)) $((H*3/4)) 300
sleep 2
adb shell cmd uimode night yes
shot discover-dark 4
tab 1; shot library-dark 3
tab 3; shot settings-dark 3
adb shell cmd uimode night no; sleep 3
tab 1; sleep 2
tapText "Shabana Playbox" && shot details-light 3 && adb shell input keyevent KEYCODE_BACK
sleep 2

# 2) التنزيل لازم يكمّل حتى لو المتجر اتقفل في النص (زي ما شاومي بتعمل)
adb uninstall com.shabana.shabana_playbox
adb shell am start -n $PKG/.MainActivity; sleep 5
adb logcat -c
adb emu network speed umts          # نت بطيء علشان نلحق نقفله في النص
adb root >/dev/null 2>&1; sleep 3
for IF in wlan0 eth0 radio0; do
  adb shell "tc qdisc add dev $IF handle ffff: ingress 2>/dev/null; tc filter add dev $IF parent ffff: protocol all u32 match u32 0 0 police rate 3mbit burst 64k drop flowid :1" 2>/dev/null
done
tab 1; sleep 3
tapText "GET" || tapText "Get" || fail "GET button not found"
read GX GY < <(python3 -c "import re;b=open('lasttap').read().split();print(b[0],b[1])" 2>/dev/null || echo "1001 1367")
# إيقاف من الدايرة نفسها
sleep 6
# الدايرة مكان زرار GET (على طرف الصف)
tapText "Stop" || adb shell input tap $(( GX - 50 )) $GY
for i in $(seq 1 10); do adb logcat -d -s ShabanaStore:I | grep -q "status com.shabana.shabana_playbox cancelled" && break; sleep 1; done
adb logcat -d -s ShabanaStore:I | grep -q "status com.shabana.shabana_playbox cancelled" || fail "stop did not cancel the download"
shot after-stop 1
sleep 2
tapText "GET" || tapText "Get" || fail "GET button not found after stop"
sleep 10
adb logcat -d -s ShabanaStore:I | grep -q "started playbox" || fail "download did not start"
adb shell am force-stop $PKG       # قفل إجباري في نص التنزيل
sleep 3
adb emu network speed full
for IF in wlan0 eth0 radio0; do adb shell "tc qdisc del dev $IF ingress" 2>/dev/null; done
adb shell am start -n $PKG/.MainActivity
sleep 4; tab 2; shot downloads-after-kill 2
for i in $(seq 1 40); do adb logcat -d -s ShabanaStore:I | grep -q "status com.shabana.shabana_playbox confirm" && break; sleep 3; done
adb logcat -d -s ShabanaStore:I | tail -15
adb logcat -d -s ShabanaStore:I | grep -q "resume playbox from [1-9]" || fail "download did not resume from the saved part"
adb logcat -d -s ShabanaStore:I | grep -q "status com.shabana.shabana_playbox confirm" || fail "download did not finish after the app was closed"
adb logcat -d | grep -q "CONFIRM_INSTALL" || fail "install confirmation did not open"
shot install-confirm 2
adb shell input keyevent KEYCODE_BACK; sleep 2
adb shell am start -n $PKG/.MainActivity; sleep 3
tab 2; shot downloads 3

# 4) التحديث التلقائي والمتجر مقفول خالص
adb uninstall com.shabana.shabana_radio
if [ -n "$OLD" ] && adb install -r -i $PKG radio-old.apk; then
  adb shell input keyevent KEYCODE_HOME; sleep 2
  adb shell am kill $PKG; sleep 2
  adb shell pidof $PKG && echo "store still running" || echo "store is closed"
  adb logcat -c
  adb shell am broadcast -a com.shabana.store.CHECK -n $PKG/.CheckReceiver
  for i in $(seq 1 45); do v=$(ver com.shabana.shabana_radio); [ -n "$v" ] && [ "$v" -gt "$OLD" ] && break; sleep 3; done
  v=$(ver com.shabana.shabana_radio); echo "radio while store closed: $OLD -> $v"
  [ -n "$v" ] && [ "$v" -gt "$OLD" ] || fail "auto-update did not run while the store was closed"
  adb logcat -d -s ShabanaStore:I | tail -6
  adb shell am start -n $PKG/.MainActivity; sleep 3
else
  fail "could not reinstall old Radio for the closed-store test"
fi

# 3) مفيش crash والتطبيق شغال
CR=$(adb logcat -d -b crash | grep -c "$PKG")
[ "$CR" = "0" ] || { adb logcat -d -b crash; fail "app crashed"; }
adb shell pidof $PKG >/dev/null || fail "app is not running"
adb logcat -d -s flutter:E | grep -v Impeller | tail -20

echo "===== RESULT: $FAIL failure(s) ====="
exit $FAIL
