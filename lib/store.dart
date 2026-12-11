import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'l10n.dart';

const selfPkg = 'com.shabana.shabana_store';
final messengerKey = GlobalKey<ScaffoldMessengerState>();

/// 'system' أو 'light' أو 'dark'
final ValueNotifier<String> themeName = ValueNotifier('system');

/// 'system' (حسب الجهاز) أو 'reduced'
final ValueNotifier<String> motionPref = ValueNotifier('system');

/// true لو المتجر شغال على تليفزيون
final ValueNotifier<bool> isTv = ValueNotifier(false);

Color hexColor(String? h, [Color fallback = const Color(0xFF5ED6C1)]) {
  final v = int.tryParse('FF${(h ?? '').replaceAll('#', '')}', radix: 16);
  return v == null ? fallback : Color(v);
}

class AppItem {
  final Map<String, dynamic> j;
  AppItem(this.j);
  String get id => j['id'];
  String get pkg => j['package'];
  String get name => j['name'];
  String get description => (isEn ? j['descriptionEn'] : j['description']) ?? '';
  String get tagline => (isEn ? j['taglineEn'] : j['tagline']) ?? description;
  String get icon => j['icon'] ?? '';
  Color get color => hexColor(j['color']);
  String get category => j['category'] ?? 'other';
  List<String> get platforms => List<String>.from(j['platforms'] ?? const ['phone', 'tv']);
  int get versionCode => (j['versionCode'] ?? 0) as int;
  String get versionName => j['versionName'] ?? '';
  String? get apkUrl => j['apkUrl'];
  int get size => (j['size'] ?? 0) as int;
  String get sizeText => size > 0 ? '${(size / 1048576).toStringAsFixed(1)} MB' : '';
  String get notes => (j['notes'] ?? '').toString().trim();
  DateTime? get date => DateTime.tryParse(j['date'] ?? '')?.toLocal();
  int get installedCode => (j['installedCode'] ?? 0) as int;
  String? get installedName => j['installedName'];
  bool get installed => installedCode > 0;
  bool get managed => j['managed'] == true;
  bool get hasUpdate => j['hasUpdate'] == true;
  bool get isSelf => pkg == selfPkg;

  bool matches(String q) {
    if (q.isEmpty) return true;
    final s = q.toLowerCase();
    return [name, j['description'], j['descriptionEn'], j['tagline'], j['taglineEn']]
        .any((v) => (v ?? '').toString().toLowerCase().contains(s));
  }
}

class Category {
  final Map<String, dynamic> j;
  Category(this.j);
  String get id => j['id'];
  String get name => (isEn ? j['name'] : j['name_ar']) ?? j['name'] ?? id;
  String get icon => j['icon'] ?? 'apps';
  Color get color => hexColor(j['color']);
}

class Release {
  final int code;
  final String version, notes;
  final DateTime? date;
  Release(Map m)
      : code = (m['code'] ?? 0) as int,
        version = m['version'] ?? '',
        notes = (m['notes'] ?? '').toString().trim(),
        date = DateTime.tryParse(m['date'] ?? '')?.toLocal();
}

/// حالة تنزيل في شاشة التنزيلات
enum DState { queued, downloading, installing, waiting, done, failed, cancelled }

class Download {
  final String pkg;
  final String name;
  final String version;
  DState state;
  int? progress;
  String? error;
  bool manual;
  DateTime at;
  DateTime lastEvent;
  Download(this.pkg, this.name, this.version, this.state, {this.manual = true})
      : at = DateTime.now(),
        lastEvent = DateTime.now();

  bool get active =>
      state == DState.queued || state == DState.downloading || state == DState.installing || state == DState.waiting;
}

/// شكل الزرار وهو شغال (بيتعرض كدايرة تقدّم)
class Busy {
  final int? progress;
  final String label;
  const Busy(this.label, [this.progress]);
}

enum Filter { all, installed, available, updates }

/// كل حالة المتجر في مكان واحد
class StoreCtl extends ChangeNotifier {
  StoreCtl._();
  static final i = StoreCtl._();
  static const ch = MethodChannel('shabana_store');

  List<AppItem> apps = [];
  List<Category> categories = [];
  bool loading = false;
  bool loaded = false;
  String? error; // مفيش بيانات خالص
  String? staleError; // آخر محاولة فشلت بس فيه بيانات محفوظة
  bool canInstall = true;
  bool updatingAll = false;
  Map<String, dynamic> settings = {
    'auto': true,
    'wifiOnly': false,
    'interval': 1,
    'lang': 'en',
    'theme': 'system',
    'motion': 'system',
  };
  Map<String, dynamic> info = {};

  /// توفير البطارية: {exempt: bool, brand: 'xiaomi'...}
  Map<String, dynamic> battery = {'exempt': true, 'brand': ''};
  bool get batteryRisk => battery['exempt'] != true;
  bool get aggressiveOem =>
      const ['xiaomi', 'redmi', 'poco', 'huawei', 'honor', 'oppo', 'vivo', 'realme', 'oneplus']
          .contains(battery['brand']);

  /// التنزيلات: النشطة والأخيرة
  final downloads = <String, Download>{};
  final _waiters = <String, Completer<bool>>{};
  Timer? _watchdog;

  List<AppItem> get updates => apps.where((a) => a.hasUpdate).toList();
  List<Download> get activeDownloads => downloads.values.where((d) => d.active).toList();
  bool get silent => info['silent'] != false;
  DateTime? get lastChecked {
    final v = (info['lastChecked'] ?? 0) as int;
    return v == 0 ? null : DateTime.fromMillisecondsSinceEpoch(v);
  }

  AppItem? byPkg(String pkg) {
    for (final a in apps) {
      if (a.pkg == pkg) return a;
    }
    return null;
  }

  Category? categoryOf(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<AppItem> inCategory(String id) => apps.where((a) => a.category == id).toList();

  List<AppItem> filtered(Filter f, String q) => apps.where((a) {
        if (!a.matches(q)) return false;
        return switch (f) {
          Filter.all => true,
          Filter.installed => a.installed,
          Filter.available => !a.installed && a.apkUrl != null,
          Filter.updates => a.hasUpdate,
        };
      }).toList();

  /// حالة الزرار لتطبيق معيّن
  Busy? busyOf(String pkg) {
    final d = downloads[pkg];
    if (d == null || !d.active) return null;
    return switch (d.state) {
      DState.downloading => Busy(t('downloading'), d.progress),
      DState.installing => Busy(t('installing')),
      DState.waiting => Busy(t('waiting')),
      _ => Busy(t('queued')),
    };
  }

  Future<void> init() async {
    ch.setMethodCallHandler(_onNative);
    try {
      settings = {...settings, ...Map<String, dynamic>.from(await ch.invokeMethod('getSettings'))};
      lang.value = settings['lang'] ?? 'en';
      themeName.value = settings['theme'] ?? 'system';
      motionPref.value = settings['motion'] ?? 'system';
      info = Map<String, dynamic>.from(await ch.invokeMethod('info'));
      isTv.value = info['tv'] == true;
    } catch (_) {}
    // التنزيلات اللي كانت شغالة قبل ما المتجر يتقفل
    await syncDownloads();
    await _loadBattery();
    // كل 30 ثانية: لو تنزيل ساكت بقاله دقيقتين نسأل أندرويد عن حالته الحقيقية بدل ما نخمّن
    _watchdog = Timer.periodic(const Duration(seconds: 30), (_) {
      final quiet = downloads.values.any((d) =>
          (d.state == DState.downloading || d.state == DState.installing || d.state == DState.queued) &&
          DateTime.now().difference(d.lastEvent) > const Duration(minutes: 2));
      if (quiet) syncDownloads();
    });
    await load(refresh: true);
  }

  Future<void> _loadBattery() async {
    try {
      battery = Map<String, dynamic>.from(await ch.invokeMethod('battery'));
    } catch (_) {}
  }

  static DState _stateOf(String s) => switch (s) {
        'queued' => DState.queued,
        'downloading' => DState.downloading,
        'installing' => DState.installing,
        'confirm' || 'fallback' => DState.waiting,
        'done' => DState.done,
        'cancelled' => DState.cancelled,
        _ => DState.failed,
      };

  /// نقرا حالة التنزيلات المحفوظة في أندرويد (بتفضل موجودة حتى لو المتجر اتقفل)
  Future<void> syncDownloads() async {
    try {
      final raw = await ch.invokeMethod<String>('getDownloads');
      final m = jsonDecode(raw ?? '{}') as Map<String, dynamic>;
      m.forEach((pkg, v) {
        final j = Map<String, dynamic>.from(v);
        final st = _stateOf(j['state'] ?? '');
        final d = downloads[pkg] ??
            Download(pkg, j['name'] ?? pkg, j['version'] ?? '', st, manual: j['auto'] != true);
        d.state = st;
        d.progress = j['progress'];
        d.error = j['error'];
        d.at = DateTime.fromMillisecondsSinceEpoch((j['at'] ?? 0) as int);
        d.lastEvent = DateTime.now();
        downloads[pkg] = d;
        if (!d.active) _finish(pkg, st == DState.done);
      });
      notifyListeners();
    } catch (_) {}
  }

  Download _entry(String pkg) {
    final d = downloads[pkg];
    if (d != null && d.active) return d;
    final a = byPkg(pkg);
    final n = Download(pkg, a?.name ?? pkg, a?.versionName ?? '', DState.downloading, manual: false);
    downloads[pkg] = n;
    return n;
  }

  Future<dynamic> _onNative(MethodCall call) async {
    final a = call.arguments is Map ? Map<String, dynamic>.from(call.arguments) : <String, dynamic>{};
    switch (call.method) {
      case 'progress':
        final d = _entry(a['package']);
        d.state = DState.downloading;
        d.progress = a['progress'];
        d.lastEvent = DateTime.now();
        notifyListeners();
      case 'status':
        final pkg = a['package'] as String;
        final d = _entry(pkg);
        d.lastEvent = DateTime.now();
        switch (a['status']) {
          case 'queued':
            d.state = DState.queued;
            d.error = a['message']; // مثلاً "مستني النت"
          case 'downloading':
            d.state = DState.downloading;
          case 'installing':
            d.state = DState.installing;
          case 'confirm':
            d.state = DState.waiting;
          case 'done':
            d.state = DState.done;
            d.at = DateTime.now();
            _finish(pkg, true);
            if (d.manual) toast('${d.name} — ${t('installedOk')}');
            await load(refresh: false);
          case 'fallback':
            // الجهاز فتح شاشة التسطيب العادية؛ النتيجة هتبان لما نرجع للمتجر
            d.state = DState.waiting;
            _finish(pkg, false);
          case 'cancelled':
            d.state = DState.cancelled;
            d.at = DateTime.now();
            _finish(pkg, false);
          case 'failed':
            d.state = DState.failed;
            d.error = a['message'] ?? t('failed');
            d.at = DateTime.now();
            _finish(pkg, false);
            if (d.manual) toast('${d.name}: ${d.error}', error: true);
        }
        notifyListeners();
      case 'resume':
        await syncDownloads();
        await _loadBattery();
        await load(refresh: false);
      case 'refreshed':
        await load(refresh: false);
    }
    return null;
  }

  void _finish(String pkg, bool ok) {
    final w = _waiters.remove(pkg);
    if (w != null && !w.isCompleted) w.complete(ok);
  }

  Future<void> load({required bool refresh}) async {
    if (refresh) {
      loading = true;
      notifyListeners();
    }
    try {
      canInstall = await ch.invokeMethod('canInstall') ?? true;
      final raw = await ch.invokeMethod<String>('getApps', {'refresh': refresh});
      final m = jsonDecode(raw!) as Map<String, dynamic>;
      final list = (m['apps'] as List).map((e) => AppItem(Map<String, dynamic>.from(e))).toList();
      list.sort((x, y) => (x.isSelf ? 1 : 0) - (y.isSelf ? 1 : 0));
      apps = list;
      categories = (m['categories'] as List? ?? []).map((e) => Category(Map<String, dynamic>.from(e))).toList();
      error = null;
      staleError = m['error'];
      info = Map<String, dynamic>.from(await ch.invokeMethod('info'));
      // اللي اتسطب من شاشة النظام العادية: نعلّمه إنه خلص
      for (final d in downloads.values) {
        final app = byPkg(d.pkg);
        if (d.state == DState.waiting && app != null && app.installed && !app.hasUpdate) {
          d.state = DState.done;
          d.at = DateTime.now();
        }
      }
    } on PlatformException catch (e) {
      if (apps.isEmpty) error = e.message ?? '';
      staleError = e.message ?? 'error';
    } finally {
      loading = false;
      loaded = true;
      notifyListeners();
    }
  }

  Future<List<Release>> history(AppItem a) async {
    try {
      final raw = await ch.invokeMethod<String>('history', {'id': a.id, 'name': a.name});
      return (jsonDecode(raw!) as List).map((e) => Release(e)).toList();
    } catch (_) {
      return [];
    }
  }

  /// بينزّل ويسطّب، وبيرجع لما النتيجة توصل
  Future<bool> install(AppItem a) async {
    if (!canInstall) {
      await ch.invokeMethod('openInstallSettings');
      return false;
    }
    final existing = downloads[a.pkg];
    if (existing != null && existing.active && existing.state != DState.queued) return false;
    final d = Download(a.pkg, a.name, a.versionName, DState.downloading)..progress = 0;
    downloads[a.pkg] = d;
    notifyListeners();
    final done = Completer<bool>();
    _waiters[a.pkg] = done;
    try {
      final started = await ch.invokeMethod('install', {'id': a.id});
      if (started == false) {
        d.manual = false; // شغالين عليه في الخلفية: نستنى أخباره من هناك
      } else {
        d.state = DState.queued;
      }
    } on PlatformException catch (e) {
      d.state = DState.failed;
      d.error = e.message ?? t('downloadFailed');
      d.at = DateTime.now();
      _finish(a.pkg, false);
      notifyListeners();
      toast('${a.name}: ${d.error}', error: true);
      return false;
    }
    // مفيش مهلة بتعلّم التنزيل إنه فشل: الحالة الحقيقية بتيجي من أندرويد (syncDownloads)
    return done.future;
  }

  Future<void> retry(String pkg) async {
    final a = byPkg(pkg);
    if (a == null) return;
    downloads.remove(pkg);
    await install(a);
  }

  Future<void> cancel(String pkg) async {
    final d = downloads[pkg];
    if (d == null) return;
    if (d.state == DState.queued) {
      d.state = DState.cancelled;
      notifyListeners();
      return;
    }
    await ch.invokeMethod('cancel', {'package': pkg});
  }

  void clearHistory() {
    downloads.removeWhere((_, d) => !d.active);
    ch.invokeMethod('clearDownloads');
    notifyListeners();
  }

  Future<void> requestBattery() async {
    await ch.invokeMethod('requestBattery');
  }

  Future<void> openAppSettings() => ch.invokeMethod('appSettings');

  /// تسجيل أي خطأ غير متوقع في الواجهة
  static void logError(Object e, StackTrace? st) {
    try {
      final trace = (st ?? '').toString().split('\n').take(8).join('\n');
      ch.invokeMethod('logError', {'error': '$e\n$trace'});
    } catch (_) {}
  }

  Future<void> updateAll() async {
    if (updatingAll) return;
    updatingAll = true;
    final list = updates..sort((x, y) => (x.isSelf ? 1 : 0) - (y.isSelf ? 1 : 0));
    for (final a in list) {
      if (downloads[a.pkg]?.active != true) {
        downloads[a.pkg] = Download(a.pkg, a.name, a.versionName, DState.queued);
      }
    }
    notifyListeners();
    try {
      for (final a in list) {
        if (downloads[a.pkg]?.state == DState.cancelled) continue;
        await install(a);
      }
    } finally {
      updatingAll = false;
      notifyListeners();
    }
  }

  Future<void> open(AppItem a) => ch.invokeMethod('open', {'package': a.pkg});
  Future<void> uninstall(AppItem a) => ch.invokeMethod('uninstall', {'package': a.pkg});
  Future<void> openInstallSettings() => ch.invokeMethod('openInstallSettings');

  Future<void> setSetting(String key, Object value) async {
    settings[key] = value;
    if (key == 'lang') lang.value = value as String;
    if (key == 'theme') themeName.value = value as String;
    if (key == 'motion') motionPref.value = value as String;
    notifyListeners();
    await ch.invokeMethod('setSetting', {'key': key, 'value': value});
  }

  Future<void> checkNow() async {
    await ch.invokeMethod('checkNow');
    await load(refresh: true);
  }

  Future<List<Map<String, dynamic>>> log() async {
    try {
      final raw = await ch.invokeMethod<String>('log');
      return (jsonDecode(raw!) as List).map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      return [];
    }
  }

  void toast(String msg, {bool error = false}) {
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Row(children: [
          Icon(error ? Icons.error_outline_rounded : Icons.check_circle_rounded,
              color: error ? const Color(0xFFFF8A7A) : const Color(0xFF4FD1BA), size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(msg)),
        ]),
      ));
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    super.dispose();
  }
}

/// التاب المفتوح في الشريط (0 اكتشف، 1 مكتبتي، 2 التنزيلات، 3 الإعدادات)
final ValueNotifier<int> shellTab = ValueNotifier(0);

/// طلب فتح البحث في مكتبتي (بيزيد كل مرة)
final ValueNotifier<int> searchRequest = ValueNotifier(0);

IconData catIcon(String name) => switch (name) {
      'tv' => Icons.live_tv_rounded,
      'radio' => Icons.radio_rounded,
      'sports' => Icons.sports_soccer_rounded,
      'tools' => Icons.construction_rounded,
      'games' => Icons.sports_esports_rounded,
      'faith' => Icons.mosque_rounded,
      _ => Icons.apps_rounded,
    };
