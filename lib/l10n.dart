import 'package:flutter/foundation.dart';

/// اللغة الحالية: 'en' (الافتراضي) أو 'ar'
final ValueNotifier<String> lang = ValueNotifier('en');

bool get isEn => lang.value != 'ar';

const _s = <String, List<String>>{
  // [English, عربي]
  'discover': ['Discover', 'اكتشف'],
  'updating': ['Updating', 'بيحدّث'],
  'stop': ['Stop', 'إيقاف'],
  'downloadsCol': ['DOWNLOADS', 'التحميلات'],
  'downloadsN': ['{n} downloads', '{n} تحميل'],
  'background': ['Background updates', 'التحديث في الخلفية'],
  'batteryOk': ['Battery saver won’t stop updates', 'توفير البطارية مش هيوقف التحديثات'],
  'batteryRisk': ['Battery saver may stop auto-updates', 'توفير البطارية ممكن يوقف التحديث التلقائي'],
  'batteryFix': ['Allow', 'اسمح'],
  'autostart': ['Autostart & battery (Xiaomi, Huawei…)', 'التشغيل التلقائي والبطارية (شاومي، هواوي…)'],
  'autostartSub': ['Turn on Autostart and set battery to “No restrictions”', 'شغّل "التشغيل التلقائي" وخلي البطارية "بدون قيود"'],
  'open2': ['Open', 'افتح'],
  'oops': ['Something went wrong on this screen', 'حصلت مشكلة في الشاشة دي'],
  'library': ['Library', 'مكتبتي'],
  'downloadsTab': ['Downloads', 'التنزيلات'],
  'categories': ['Categories', 'التصنيفات'],
  'moreCategories': ['More categories', 'تصنيفات تانية'],
  'searchApps': ['Search apps', 'دوّر على تطبيق'],
  'filterAll': ['All', 'الكل'],
  'filterInstalled': ['Installed', 'المثبّتة'],
  'filterAvailable': ['Available', 'المتاحة'],
  'filterUpdates': ['Updates', 'فيها تحديث'],
  'noResults': ['No apps match', 'مفيش تطبيقات بالشكل ده'],
  'noResultsSub': ['Try another word or filter.', 'جرّب كلمة أو فلتر تاني.'],
  'inProgress': ['In progress', 'شغّال دلوقتي'],
  'failedSec': ['Not installed', 'ماتسطبش'],
  'completed': ['Completed', 'خلصت'],
  'clear': ['Clear', 'مسح'],
  'cancel': ['Cancel', 'إلغاء'],
  'queued': ['Queued', 'في الدور'],
  'cancelledLabel': ['Cancelled', 'اتلغى'],
  'noDownloads': ['No downloads', 'مفيش تنزيلات'],
  'noDownloadsSub': ['Installs and updates show up here.', 'التثبيت والتحديثات هيظهروا هنا.'],
  'noResponse': ['No response — try again', 'مفيش رد، جرّب تاني'],
  'appsCount': ['{n} apps', '{n} تطبيقات'],
  'oneApp': ['1 app', 'تطبيق واحد'],
  'comingSoon': ['Coming soon', 'قريبًا'],
  'phone': ['Phone', 'موبايل'],
  'androidTv': ['Android TV', 'Android TV'],
  'staleBanner': ["Couldn't refresh — showing data from {t}", 'مقدرش يحدّث، دي بيانات من {t}'],
  'motion': ['Motion', 'الحركة'],
  'motionSystem': ['Follow device', 'زي الجهاز'],
  'motionReduced': ['Reduced', 'أقل حركة'],
  'catTag': ['CATEGORY', 'التصنيف'],
  'spotlight': ['SPOTLIGHT', 'تحت الضوء'],
  'automatic': ['Automatic', 'تلقائي'],
  'ofSize': ['{a} of {b}', '{a} من {b}'],
  'categoryEmpty': ['Apps in this category are on the way.', 'تطبيقات التصنيف ده جاية قريب.'],
  'updates': ['Updates', 'التحديثات'],
  'settings': ['Settings', 'الإعدادات'],
  'featured': ['FEATURED', 'مميّز'],
  'updateReady': ['UPDATE AVAILABLE', 'فيه تحديث'],
  'newApp': ['NEW', 'جديد'],
  'allApps': ['All apps', 'كل التطبيقات'],
  'yourApps': ['Installed', 'المثبّتة'],
  'install': ['Get', 'تثبيت'],
  'update': ['Update', 'تحديث'],
  'open': ['Open', 'فتح'],
  'uninstall': ['Uninstall', 'مسح'],
  'upToDate': ['Latest', 'محدّث'],
  'soon': ['Soon', 'قريبًا'],
  'updateAll': ['Update all', 'حدّث الكل'],
  'updatesAvail': ['{n} updates available', 'فيه {n} تحديث'],
  'oneUpdate': ['1 update available', 'فيه تحديث واحد'],
  'allUpToDate': ['All apps are up to date', 'كل التطبيقات محدّثة'],
  'autoOnShort': ['Auto-update on', 'التحديث التلقائي شغال'],
  'autoOffShort': ['Auto-update off', 'التحديث التلقائي مقفول'],
  'autoEvery': ['Checks every {h}h and installs in the background', 'بيشيك كل {h} ساعة وبيسطّب في الخلفية'],
  'autoDisabled': ['Turn it on to keep your apps updated automatically', 'شغّله علشان تطبيقاتك تتحدّث لوحدها'],
  'silentNote': ['Updates install silently on this device', 'التحديثات بتتسطب من غير ما تدوس على الجهاز ده'],
  'tapNote': ['This device needs one tap to install each update', 'الجهاز ده محتاج ضغطة واحدة لكل تحديث'],
  'lastCheck': ['Last checked {t}', 'آخر تشييك {t}'],
  'never': ['Not checked yet', 'لسه ماشيّكش'],
  'checkNow': ['Check now', 'شيّك دلوقتي'],
  'checking': ['Checking…', 'بيشيك…'],
  'pending': ['Pending', 'مستني التحديث'],
  'recentlyUpdated': ['Recently updated', 'اتحدّثت مؤخرًا'],
  'noRecent': ['No updates yet', 'لسه مفيش تحديثات'],
  'auto': ['Automatic', 'تلقائي'],
  'manual': ['Manual', 'يدوي'],
  'installedOk': ['Installed ✓', 'اتسطب ✓'],
  'failed': ['Failed', 'فشل'],
  'downloadFailed': ['Download failed', 'فشل التنزيل'],
  'offline': ["You're offline — showing saved data", 'مفيش نت، دي آخر نسخة محفوظة'],
  'cantReach': ["Can't reach the store", 'مش قادر يوصل للمتجر'],
  'cantReachSub': ['Check your connection and try again.', 'اتأكد من النت وجرّب تاني.'],
  'retry': ['Try again', 'جرّب تاني'],
  'permTitle': ['Allow app installs', 'اسمح بتثبيت التطبيقات'],
  'permBody': ['Enable “Allow from this source” once so the store can install and update apps.',
      'فعّل "السماح من المصدر ده" مرة واحدة علشان المتجر يقدر يسطّب ويحدّث.'],
  'enable': ['Enable', 'فعّل'],
  'outsideInstall': ['Installed outside the store — the first update needs your OK, then it’s automatic.',
      'متسطب من برّه المتجر: أول تحديث هيطلب موافقتك، وبعدها هيبقى أوتوماتيك.'],
  'whatsNew': ["What's New", 'الجديد'],
  'history': ['Version History', 'سجل النسخ'],
  'about': ['About this app', 'عن التطبيق'],
  'noNotes': ['Improvements and bug fixes.', 'تحسينات وإصلاحات.'],
  'version': ['VERSION', 'النسخة'],
  'size': ['SIZE', 'الحجم'],
  'updated': ['UPDATED', 'آخر تحديث'],
  'autoCol': ['UPDATES', 'التحديث'],
  'autoYes': ['Auto', 'تلقائي'],
  'autoNo': ['Manual', 'يدوي'],
  'installedV': ['Installed {v}', 'مثبّت {v}'],
  'appearance': ['Appearance', 'الشكل'],
  'system': ['System', 'النظام'],
  'light': ['Light', 'فاتح'],
  'dark': ['Dark', 'غامق'],
  'language': ['Language', 'اللغة'],
  'autoUpdates': ['Automatic updates', 'التحديث التلقائي'],
  'autoUpdate': ['Auto-update apps', 'تحديث التطبيقات تلقائيًا'],
  'autoUpdateSub': ['Download and install updates in the background', 'ينزّل ويسطّب التحديثات في الخلفية'],
  'wifiOnly': ['Over Wi-Fi only', 'على الواي فاي بس'],
  'wifiOnlySub': ["Don't use mobile data", 'مايستخدمش باقة الموبايل'],
  'checkEvery': ['Check every', 'يشيك كل'],
  'hours': ['{h}h', '{h} س'],
  'aboutStore': ['About', 'عن المتجر'],
  'device': ['Device', 'الجهاز'],
  'storeVersion': ['Store version', 'نسخة المتجر'],
  'silentInstall': ['Silent install', 'تثبيت صامت'],
  'supported': ['Supported', 'مدعوم'],
  'needsTap': ['Needs a tap', 'محتاج ضغطة'],
  'madeBy': ['Made with care by Ahmed Shabana', 'صنع بواسطة أحمد شبانة'],
  'justNow': ['just now', 'دلوقتي'],
  'minAgo': ['{n} min ago', 'من {n} دقيقة'],
  'hourAgo': ['{n}h ago', 'من {n} ساعة'],
  'dayAgo': ['{n}d ago', 'من {n} يوم'],
  'downloading': ['Downloading', 'بينزّل'],
  'installing': ['Installing', 'بيسطّب'],
  'waiting': ['Waiting for you', 'مستني موافقتك'],
};

String t(String key, [Map<String, Object> args = const {}]) {
  var s = _s[key]?[isEn ? 0 : 1] ?? key;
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

const _monthsEn = ['JANUARY', 'FEBRUARY', 'MARCH', 'APRIL', 'MAY', 'JUNE', 'JULY', 'AUGUST', 'SEPTEMBER', 'OCTOBER', 'NOVEMBER', 'DECEMBER'];
const _daysEn = ['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY', 'SATURDAY', 'SUNDAY'];
const _monthsAr = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
const _daysAr = ['الاتنين', 'التلات', 'الأربع', 'الخميس', 'الجمعة', 'السبت', 'الحد'];

/// "THURSDAY, DECEMBER 10" زي App Store
String todayLine() {
  final d = DateTime.now();
  return isEn
      ? '${_daysEn[d.weekday - 1]}, ${_monthsEn[d.month - 1]} ${d.day}'
      : '${_daysAr[d.weekday - 1]} ${d.day} ${_monthsAr[d.month - 1]}';
}
