import 'package:flutter/foundation.dart';

/// اللغة الحالية: 'ar' أو 'en'
final ValueNotifier<String> lang = ValueNotifier('ar');

bool get isEn => lang.value == 'en';

const _s = <String, List<String>>{
  // [عربي, English]
  'tagline': ['كل تطبيقاتك في مكان واحد', 'All your apps in one place'],
  'checking': ['بيشيك على التحديثات...', 'Checking for updates...'],
  'updatesCount': ['فيه {n} تحديث جديد', '{n} updates available'],
  'oneUpdate': ['فيه تحديث جديد', '1 update available'],
  'allUpToDate': ['كله محدّث', 'Everything is up to date'],
  'autoOn': ['التحديث التلقائي شغال كل {h} ساعة', 'Auto-update runs every {h}h'],
  'autoOff': ['التحديث التلقائي متوقف', 'Auto-update is off'],
  'updateAll': ['حدّث الكل', 'Update all'],
  'updatingAll': ['بيحدّث الكل...', 'Updating all...'],
  'myApps': ['التطبيقات', 'Apps'],
  'install': ['تثبيت', 'Install'],
  'update': ['تحديث', 'Update'],
  'open': ['فتح', 'Open'],
  'uninstall': ['مسح', 'Uninstall'],
  'upToDate': ['محدّث', 'Up to date'],
  'soon': ['قريبًا', 'Coming soon'],
  'installed': ['مثبّت', 'Installed'],
  'available': ['متاح', 'Available'],
  'notInstalled': ['مش مثبّت', 'Not installed'],
  'newBadge': ['جديد', 'NEW'],
  'autoBadge': ['تحديث تلقائي', 'Auto-updates'],
  'downloading': ['بينزّل {p}%', 'Downloading {p}%'],
  'starting': ['بيبدأ...', 'Starting...'],
  'installing': ['بيسطّب...', 'Installing...'],
  'waitingConfirm': ['مستني موافقتك...', 'Waiting for you...'],
  'installedOk': ['اتسطب بنجاح ✓', 'Installed successfully ✓'],
  'failed': ['فشل', 'Failed'],
  'downloadFailed': ['فشل التنزيل', 'Download failed'],
  'offline': ['مفيش نت، دي آخر نسخة محفوظة', 'Offline — showing saved data'],
  'cantReach': ['مش قادر يوصل للمتجر. اتأكد من النت.', "Can't reach the store. Check your connection."],
  'retry': ['جرّب تاني', 'Retry'],
  'permTitle': ['فعّل صلاحية التثبيت', 'Allow installing apps'],
  'permBody': [
    'علشان المتجر يقدر يسطّب ويحدّث، فعّل "السماح من المصدر ده" مرة واحدة بس.',
    'To install and update apps, enable "Allow from this source" once.'
  ],
  'enable': ['فعّل', 'Enable'],
  'oldAndroid': [
    'الجهاز ده أقدم من Android 12: التحديثات هتنزل لوحدها، بس هيطلب منك تدوس "تحديث".',
    'This device is older than Android 12: updates download automatically, but need one tap to install.'
  ],
  'outsideInstall': [
    'متسطب من برّه المتجر: أول تحديث هيطلب موافقتك، وبعد كده هيبقى أوتوماتيك.',
    'Installed outside the store: the first update needs your OK, then it becomes automatic.'
  ],
  'whatsNew': ['الجديد', "What's new"],
  'history': ['سجل النسخ', 'Version history'],
  'noNotes': ['تحسينات وإصلاحات', 'Improvements and fixes'],
  'about': ['عن التطبيق', 'About'],
  'version': ['النسخة', 'Version'],
  'size': ['الحجم', 'Size'],
  'updated': ['آخر تحديث', 'Updated'],
  'settings': ['الإعدادات', 'Settings'],
  'updatesSection': ['التحديثات', 'Updates'],
  'autoUpdate': ['تحديث تلقائي', 'Auto-update'],
  'autoUpdateSub': ['ينزّل ويسطّب التحديثات لوحده', 'Download and install updates automatically'],
  'wifiOnly': ['على الواي فاي بس', 'Wi-Fi only'],
  'wifiOnlySub': ['مايستخدمش باقة الموبايل', "Don't use mobile data"],
  'checkEvery': ['يشيك كل', 'Check every'],
  'hours': ['{h} ساعة', '{h}h'],
  'checkNow': ['شيّك دلوقتي', 'Check now'],
  'checkStarted': ['بيشيك دلوقتي...', 'Checking now...'],
  'language': ['اللغة', 'Language'],
  'recent': ['آخر التحديثات', 'Recent updates'],
  'noRecent': ['لسه مفيش تحديثات', 'No updates yet'],
  'auto': ['تلقائي', 'auto'],
  'manual': ['يدوي', 'manual'],
  'aboutStore': ['عن المتجر', 'About the store'],
  'device': ['الجهاز', 'Device'],
  'silentYes': ['التحديث بيتسطب من غير ما تدوس ✓', 'Updates install silently ✓'],
  'silentNo': ['التحديث محتاج ضغطة موافقة', 'Updates need one tap to install'],
  'madeBy': ['صنع بواسطة أحمد شبانة', 'Made by Ahmed Shabana'],
  'justNow': ['دلوقتي', 'just now'],
  'minAgo': ['من {n} دقيقة', '{n} min ago'],
  'hourAgo': ['من {n} ساعة', '{n}h ago'],
  'dayAgo': ['من {n} يوم', '{n}d ago'],
  'lastCheck': ['آخر تشييك {t}', 'Last checked {t}'],
};

String t(String key, [Map<String, Object> args = const {}]) {
  var s = _s[key]?[isEn ? 1 : 0] ?? key;
  args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
  return s;
}

String ago(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return t('justNow');
  if (diff.inHours < 1) return t('minAgo', {'n': diff.inMinutes});
  if (diff.inDays < 1) return t('hourAgo', {'n': diff.inHours});
  return t('dayAgo', {'n': diff.inDays});
}
