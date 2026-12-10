import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'l10n.dart';

const selfPkg = 'com.shabana.shabana_store';

/// 'system' أو 'light' أو 'dark'
final ValueNotifier<String> themeName = ValueNotifier('system');
final messengerKey = GlobalKey<ScaffoldMessengerState>();

class AppItem {
  final Map<String, dynamic> j;
  AppItem(this.j);
  String get id => j['id'];
  String get pkg => j['package'];
  String get name => j['name'];
  String get description => (isEn ? j['descriptionEn'] : j['description']) ?? '';
  String get icon => j['icon'] ?? '';
  Color get color {
    final h = (j['color'] ?? '#5ED6C1').toString().replaceAll('#', '');
    return Color(int.tryParse('FF$h', radix: 16) ?? 0xFF5ED6C1);
  }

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

class Busy {
  final int? progress; // null = شغال من غير نسبة
  final String label;
  const Busy(this.label, [this.progress]);
}

/// كل حالة المتجر في مكان واحد
class StoreCtl extends ChangeNotifier {
  StoreCtl._();
  static final i = StoreCtl._();
  static const ch = MethodChannel('shabana_store');

  List<AppItem> apps = [];
  bool loading = false;
  bool loaded = false;
  String? error;
  bool canInstall = true;
  bool updatingAll = false;
  Map<String, dynamic> settings = {'auto': true, 'wifiOnly': false, 'interval': 1, 'lang': 'en', 'theme': 'system'};
  Map<String, dynamic> info = {};
  final busy = <String, Busy>{};
  final _waiters = <String, Completer<bool>>{};

  List<AppItem> get updates => apps.where((a) => a.hasUpdate).toList();
  bool get silent => info['silent'] != false;
  DateTime? get lastChecked {
    final v = (info['lastChecked'] ?? 0) as int;
    return v == 0 ? null : DateTime.fromMillisecondsSinceEpoch(v);
  }

  Future<void> init() async {
    ch.setMethodCallHandler(_onNative);
    try {
      settings = Map<String, dynamic>.from(await ch.invokeMethod('getSettings'));
      lang.value = settings['lang'] ?? 'en';
      themeName.value = settings['theme'] ?? 'system';
    } catch (_) {}
    await load(refresh: true);
  }

  Future<dynamic> _onNative(MethodCall call) async {
    final a = call.arguments is Map ? Map<String, dynamic>.from(call.arguments) : <String, dynamic>{};
    switch (call.method) {
      case 'progress':
        busy[a['package']] = Busy(t('downloading'), a['progress']);
        notifyListeners();
      case 'status':
        final pkg = a['package'] as String;
        switch (a['status']) {
          case 'installing':
            busy[pkg] = Busy(t('installing'));
            notifyListeners();
          case 'confirm':
            busy[pkg] = Busy(t('waiting'));
            notifyListeners();
          case 'done':
            busy.remove(pkg);
            _finish(pkg, true);
            toast(t('installedOk'));
            await load(refresh: false);
          case 'fallback':
            // الجهاز طلب شاشة التسطيب العادية
            busy.remove(pkg);
            _finish(pkg, false);
            notifyListeners();
          case 'cancelled':
            busy.remove(pkg);
            _finish(pkg, false);
            if (a['message'] != null) toast(a['message'], error: true);
            notifyListeners();
          case 'failed':
            busy.remove(pkg);
            _finish(pkg, false);
            toast(a['message'] ?? t('failed'), error: true);
            notifyListeners();
        }
      case 'resume':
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
      final list = (jsonDecode(raw!) as List).map((e) => AppItem(Map<String, dynamic>.from(e))).toList();
      list.sort((x, y) => (x.isSelf ? 1 : 0) - (y.isSelf ? 1 : 0));
      apps = list;
      error = null;
      info = Map<String, dynamic>.from(await ch.invokeMethod('info'));
    } on PlatformException catch (e) {
      if (apps.isEmpty) {
        error = e.message ?? '';
      } else if (refresh) {
        toast(t('offline'), error: true);
      }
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

  /// بينزّل ويسطّب، وبيرجع لما التسطيب يخلص (أو يفشل)
  Future<bool> install(AppItem a) async {
    if (!canInstall) {
      await ch.invokeMethod('openInstallSettings');
      return false;
    }
    if (busy.containsKey(a.pkg)) return false;
    busy[a.pkg] = Busy(t('downloading'), 0);
    notifyListeners();
    final done = Completer<bool>();
    _waiters[a.pkg] = done;
    try {
      final started = await ch.invokeMethod('install', {'id': a.id});
      if (started == false) {
        _waiters.remove(a.pkg);
        return false; // بيتنزّل في الخلفية أصلاً
      }
    } on PlatformException catch (e) {
      busy.remove(a.pkg);
      _waiters.remove(a.pkg);
      notifyListeners();
      toast('${t('downloadFailed')}: ${e.message}', error: true);
      return false;
    }
    return done.future.timeout(const Duration(minutes: 10), onTimeout: () => false);
  }

  Future<void> updateAll() async {
    if (updatingAll) return;
    updatingAll = true;
    notifyListeners();
    try {
      // المتجر نفسه آخر واحد
      final list = updates..sort((x, y) => (x.isSelf ? 1 : 0) - (y.isSelf ? 1 : 0));
      for (final a in list) {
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
    notifyListeners();
    await ch.invokeMethod('setSetting', {'key': key, 'value': value});
  }

  Future<void> checkNow() async {
    toast(t('checking'));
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
}
