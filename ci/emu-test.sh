#!/bin/bash
# اختبار التنزيل من الزرار + تحديث المتجر لنفسه
set -x
APK=app_build/build/app/outputs/flutter-apk/app-release.apk
PKG=com.shabana.shabana_store
mkdir -p shots
read W H < <(adb shell wm size | tail -1 | sed 's/.*: //; s/x/ /')
n=0
shot() { n=$((n+1)); adb exec-out screencap -p > "shots/$(printf %02d $n)-$1.png"; }
ver() { adb shell dumpsys package $1 | grep -m1 -o "versionCode=[0-9]*" || echo "not installed"; }
tapText() {
  adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1
  adb shell cat /sdcard/u.xml > u.xml
  python3 - "$1" <<'PY'
import re,sys,subprocess
t=sys.argv[1]; x=open('u.xml',encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'<node [^>]*>', x):
    n=m.group(0)
    txt=re.search(r'text="([^"]*)"',n).group(1); cd=re.search(r'content-desc="([^"]*)"',n).group(1)
    if t in (txt, cd) or cd.startswith(t+'\n') or cd.endswith('\n'+t):
        b=list(map(int,re.findall(r'\d+',re.search(r'bounds="([^"]*)"',n).group(1))))
        print('tap',t,b); subprocess.run(['adb','shell','input','tap',str((b[0]+b[2])//2),str((b[1]+b[3])//2)]); break
else:
    print('NOT FOUND',t); print(re.findall(r'content-desc="([^"]+)"',x)[:40])
PY
}

adb shell settings put global hide_error_dialogs 1
sleep 20
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS
adb install -r -g "$APK"
adb shell appops set $PKG REQUEST_INSTALL_PACKAGES allow
echo "=====STORE BEFORE $(ver $PKG)"

adb logcat -c
adb shell am start -n $PKG/.MainActivity
for s in 6 10 15 15 20 20 20; do sleep $s; shot open; echo "store $(ver $PKG) pid=$(adb shell pidof $PKG)"; done
echo "=====STORE AFTER AUTO $(ver $PKG)"

# نفتح تاني ونضغط GET على تطبيق مش متسطب (طريق الزرار)
adb shell am start -n $PKG/.MainActivity
sleep 8; shot before-get
tapText GET
for s in 2 3 5 5 10 10 15 15 20; do sleep $s; shot get; echo "radio $(ver com.shabana.shabana_radio) playbox $(ver com.shabana.shabana_playbox)"; done

echo "=====LOG====="
adb logcat -d | grep -iE "shabana|PackageInstaller|InstallReceiver|WM-|flutter|AndroidRuntime" | grep -vE "Stylus|ziparchive|dex2oat|artd|AiAi|SafetyLabel|Telecom|CarrierSvc|ImsResolver|Blockstore|SdkSandbox" | tail -150
exit 0
