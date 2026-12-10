#!/bin/bash
# اختبار على emulator: crash + صور للشاشات + اختبار التحديث الأوتوماتيك الحقيقي
set -x
APK=app_build/build/app/outputs/flutter-apk/app-release.apk
PKG=com.shabana.shabana_store
mkdir -p shots
read W H < <(adb shell wm size | tail -1 | sed 's/.*: //; s/x/ /')
echo "screen ${W}x${H}"
shot() { sleep "${2:-3}"; adb exec-out screencap -p > "shots/$1.png"; }
tap() { adb shell input tap "$1" "$2"; }
navY=$((H - 150))

# نقفل رسايل "مش بيستجيب" بتاعة الـ emulator
adb shell settings put global hide_error_dialogs 1
sleep 20
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS
adb install -r -g "$APK"
adb shell appops set $PKG REQUEST_INSTALL_PACKAGES allow

# نسخة قديمة من Radio "متسطبة من المتجر" علشان نشوف هيتحدث لوحده ولا لأ
curl -sfL -o radio-old.apk "https://github.com/ahmedadelshbana/Shabana-Store/releases/download/radio-13/radio.apk" \
  && adb install -r -i $PKG radio-old.apk
echo "=====RADIO BEFORE====="; adb shell dumpsys package com.shabana.shabana_radio | grep -E "versionCode|installerPackageName" | head -3

adb shell cmd uimode night no
adb logcat -c
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS
adb shell am start -n $PKG/.MainActivity
shot discover-light 12
adb shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/4)) 400
shot discover-light-scrolled 2
adb shell input swipe $((W/2)) $((H/4)) $((W/2)) $((H*3/4)) 300
adb shell cmd uimode night yes
shot discover-dark 4
tap $((W/2)) $navY;            shot updates-dark 3
tap $((W*5/6)) $navY;          shot settings-dark 3
adb shell cmd uimode night no
shot settings-light 4
tap $((W/6)) $navY;            sleep 2
tap $((W/2)) $((H*30/100));    shot details-light 3
adb shell cmd uimode night yes
shot details-dark 4
adb shell input keyevent KEYCODE_BACK
shot after-back 3

# نستنى التحديث الأوتوماتيك اللي بيشتغل أول ما المتجر يتفتح
for i in $(seq 1 24); do
  v=$(adb shell dumpsys package com.shabana.shabana_radio | grep -m1 versionCode | sed 's/.*versionCode=\([0-9]*\).*/\1/')
  echo "radio versionCode=$v"
  [ -n "$v" ] && [ "$v" -gt 13 ] && break
  sleep 5
done
echo "=====RADIO AFTER====="; adb shell dumpsys package com.shabana.shabana_radio | grep -E "versionCode|installerPackageName|lastUpdateTime" | head -4
tap $((W/2)) $navY; shot updates-after 4
# عربي
adb shell cmd uimode night no; sleep 3
tap $((W*5/6)) $navY; shot settings-pre 3
tap $((W/4)) $((H*503/1000)); shot settings-ar 4
tap $((W/6)) $navY; shot discover-ar 4
tap $((W/2)) $navY; shot updates-ar 3

echo "=====CRASH====="; adb logcat -d -b crash
echo "=====FLUTTER====="; adb logcat -d -s flutter:* | grep -v Impeller | head -60
echo "=====INSTALL====="; adb logcat -d | grep -iE "PackageInstaller|shabana|INSTALL_FAILED|WM-" | grep -v "Stylus" | tail -40
adb shell pidof $PKG && echo "APP IS RUNNING" || echo "APP NOT RUNNING"
exit 0
