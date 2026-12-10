// Shabana Store
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';

void main() => runApp(const StoreApp());

const _ch = MethodChannel('shabana_store');

class C {
  static const bg = Color(0xFF06121A);
  static const bg2 = Color(0xFF0D2230);
  static const glass = Color(0x16FFFFFF);
  static const border = Color(0x26FFFFFF);
  static const accent = Color(0xFF5ED6C1);
  static const gold = Color(0xFFE8C77A);
  static const muted = Color(0xFF9DB0BD);
  static const danger = Color(0xFFE88A7A);
}

class StoreApp extends StatelessWidget {
  const StoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: C.bg,
      colorScheme: const ColorScheme.dark(primary: C.accent, secondary: C.gold, surface: C.bg2),
    );
    return MaterialApp(
      title: 'Shabana Store',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(textTheme: GoogleFonts.cairoTextTheme(base.textTheme)),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // زرار OK في ريموت التليفزيون = ضغطة
      shortcuts: {
        ...WidgetsApp.defaultShortcuts,
        const SingleActivator(LogicalKeyboardKey.select): const ActivateIntent(),
      },
      home: const HomePage(),
    );
  }
}

class StoreItem {
  final Map<String, dynamic> j;
  StoreItem(this.j);
  String get id => j['id'];
  String get pkg => j['package'];
  String get name => j['name'];
  String get description => j['description'] ?? '';
  String get icon => j['icon'] ?? '';
  String get versionName => j['versionName'] ?? '';
  String? get apkUrl => j['apkUrl'];
  int get size => (j['size'] ?? 0) as int;
  String get notes => (j['notes'] ?? '').toString().trim();
  int get installedCode => (j['installedCode'] ?? 0) as int;
  String? get installedName => j['installedName'];
  bool get installed => installedCode > 0;
  bool get managed => j['managed'] == true;
  bool get hasUpdate => j['hasUpdate'] == true;
}

/// حالة تنزيل/تسطيب تطبيق: progress من 0 لـ 100، أو null = شغال من غير نسبة
class Busy {
  final int? progress;
  final String label;
  const Busy(this.label, [this.progress]);
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<StoreItem> apps = [];
  bool loading = true;
  String? error;
  bool auto = true;
  bool canInstall = true;
  bool silent = true;
  int lastChecked = 0;
  final busy = <String, Busy>{};
  static const selfPkg = 'com.shabana.shabana_store';

  @override
  void initState() {
    super.initState();
    _ch.setMethodCallHandler(_onNative);
    _init();
  }

  Future<void> _init() async {
    try {
      auto = await _ch.invokeMethod('getAuto') ?? true;
      final info = Map<String, dynamic>.from(await _ch.invokeMethod('info'));
      silent = info['silent'] == true;
    } catch (_) {}
    await load(refresh: true);
  }

  Future<dynamic> _onNative(MethodCall call) async {
    final a = call.arguments is Map ? Map<String, dynamic>.from(call.arguments) : <String, dynamic>{};
    switch (call.method) {
      case 'progress':
        setState(() => busy[a['package']] = Busy('بينزّل ${a['progress']}%', a['progress']));
      case 'status':
        final pkg = a['package'] as String;
        switch (a['status']) {
          case 'installing':
            setState(() => busy[pkg] = const Busy('بيسطّب...'));
          case 'confirm':
            setState(() => busy[pkg] = const Busy('مستني موافقتك...'));
          case 'done':
            busy.remove(pkg);
            _toast('اتسطب بنجاح ✓');
            await load(refresh: false);
          case 'cancelled':
            setState(() => busy.remove(pkg));
          case 'failed':
            setState(() => busy.remove(pkg));
            _toast(a['message'] ?? 'فشل التسطيب', error: true);
        }
      case 'resume':
        // رجع من الإعدادات أو من شاشة التسطيب
        await load(refresh: false);
    }
    return null;
  }

  Future<void> load({required bool refresh}) async {
    if (refresh) setState(() => loading = true);
    try {
      canInstall = await _ch.invokeMethod('canInstall') ?? true;
      final raw = await _ch.invokeMethod<String>('getApps', {'refresh': refresh});
      final list = (jsonDecode(raw!) as List).map((e) => StoreItem(Map<String, dynamic>.from(e))).toList();
      final info = Map<String, dynamic>.from(await _ch.invokeMethod('info'));
      // المتجر نفسه في الآخر
      list.sort((x, y) => (x.pkg == selfPkg ? 1 : 0) - (y.pkg == selfPkg ? 1 : 0));
      setState(() {
        apps = list;
        error = null;
        lastChecked = (info['lastChecked'] ?? 0) as int;
      });
    } on PlatformException catch (e) {
      setState(() => error = apps.isEmpty ? 'مش قادر يوصل للمتجر. اتأكد من النت.\n${e.message ?? ''}' : null);
      if (apps.isNotEmpty) _toast('مفيش نت، دي آخر نسخة محفوظة', error: true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> install(StoreItem app) async {
    if (!canInstall) {
      await _ch.invokeMethod('openInstallSettings');
      return;
    }
    setState(() => busy[app.pkg] = const Busy('بيبدأ التنزيل...', 0));
    try {
      await _ch.invokeMethod('install', {'id': app.id});
    } on PlatformException catch (e) {
      setState(() => busy.remove(app.pkg));
      _toast('فشل التنزيل: ${e.message}', error: true);
    }
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.cairo()),
      backgroundColor: error ? const Color(0xFF5A2A26) : C.bg2,
      behavior: SnackBarBehavior.floating,
    ));
  }

  String _ago() {
    if (lastChecked == 0) return '';
    final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(lastChecked));
    if (d.inMinutes < 1) return 'اتشيّك دلوقتي';
    if (d.inHours < 1) return 'آخر تشييك من ${d.inMinutes} دقيقة';
    if (d.inDays < 1) return 'آخر تشييك من ${d.inHours} ساعة';
    return 'آخر تشييك من ${d.inDays} يوم';
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final cols = w > 1100 ? 3 : (w > 700 ? 2 : 1);
    final updates = apps.where((a) => a.hasUpdate).length;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0E303E), C.bg],
          ),
        ),
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: () => load(refresh: true),
            child: ListView(
              padding: EdgeInsets.symmetric(horizontal: w > 700 ? 40 : 16, vertical: 16),
              children: [
                _header(updates),
                const SizedBox(height: 16),
                if (!canInstall) _permissionBanner(),
                if (!silent) _note(
                  Icons.info_outline,
                  'الجهاز ده أقدم من Android 12: التحديثات هتنزل لوحدها، بس هيطلب منك تدوس "تحديث" علشان تتسطب.',
                ),
                if (loading && apps.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(60),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (error != null)
                  _errorBox()
                else
                  _grid(cols),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(int updates) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.asset('assets/logo.png', width: 56, height: 56),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Shabana Store', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              Text(
                updates > 0 ? 'فيه $updates تحديث جديد' : (_ago().isEmpty ? 'كل تطبيقاتك في مكان واحد' : '${_ago()} • كله محدّث'),
                style: TextStyle(color: updates > 0 ? C.gold : C.muted, fontSize: 13),
              ),
            ],
          ),
        ),
        Column(
          children: [
            Switch(
              value: auto,
              onChanged: (v) async {
                setState(() => auto = v);
                await _ch.invokeMethod('setAuto', {'value': v});
              },
            ),
            const Text('تحديث تلقائي', style: TextStyle(fontSize: 11, color: C.muted)),
          ],
        ),
        const SizedBox(width: 6),
        IconButton(
          tooltip: 'تحديث القائمة',
          onPressed: loading ? null : () => load(refresh: true),
          icon: loading
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.refresh_rounded),
        ),
      ],
    );
  }

  Widget _permissionBanner() {
    return _glass(
      margin: const EdgeInsets.only(bottom: 14),
      border: C.gold.withValues(alpha: 0.5),
      child: Row(
        children: [
          const Icon(Icons.lock_open_rounded, color: C.gold),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'علشان المتجر يقدر يسطّب ويحدّث، لازم تفعّل "السماح من المصدر ده" مرة واحدة بس.',
              style: TextStyle(fontSize: 14),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            autofocus: true,
            style: _btn(C.gold),
            onPressed: () => _ch.invokeMethod('openInstallSettings'),
            child: const Text('فعّل'),
          ),
        ],
      ),
    );
  }

  Widget _note(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          children: [
            Icon(icon, size: 18, color: C.muted),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: const TextStyle(color: C.muted, fontSize: 12.5))),
          ],
        ),
      );

  Widget _errorBox() => _glass(
        child: Column(
          children: [
            const Icon(Icons.wifi_off_rounded, size: 40, color: C.muted),
            const SizedBox(height: 8),
            Text(error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(autofocus: true, style: _btn(C.accent), onPressed: () => load(refresh: true), child: const Text('جرّب تاني')),
          ],
        ),
      );

  Widget _grid(int cols) {
    final rows = <Widget>[];
    for (var i = 0; i < apps.length; i += cols) {
      final chunk = apps.sublist(i, (i + cols).clamp(0, apps.length));
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var k = 0; k < cols; k++) ...[
                if (k > 0) const SizedBox(width: 14),
                Expanded(child: k < chunk.length ? _card(chunk[k], autofocus: i + k == 0 && canInstall) : const SizedBox()),
              ],
            ],
          ),
        ),
      ));
    }
    return Column(children: rows);
  }

  Widget _card(StoreItem a, {bool autofocus = false}) {
    final b = busy[a.pkg];
    final isSelf = a.pkg == selfPkg;
    final mb = a.size > 0 ? ' • ${(a.size / 1048576).toStringAsFixed(1)} MB' : '';

    String? versionLine;
    if (a.installed && a.hasUpdate) {
      versionLine = '${a.installedName} ← ${a.versionName}$mb';
    } else if (a.installed) {
      versionLine = 'مثبّت ${a.installedName ?? ''}';
    } else if (a.apkUrl != null) {
      versionLine = 'نسخة ${a.versionName}$mb';
    }

    Widget action;
    if (b != null) {
      action = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: b.progress == null ? null : b.progress! / 100,
              minHeight: 8,
              backgroundColor: Colors.white12,
            ),
          ),
          const SizedBox(height: 6),
          Text(b.label, style: const TextStyle(fontSize: 12.5, color: C.muted)),
        ],
      );
    } else if (a.apkUrl == null) {
      action = const Text('قريبًا', style: TextStyle(color: C.muted));
    } else {
      final String label;
      final Color color;
      VoidCallback? onTap;
      if (!a.installed) {
        label = 'تثبيت';
        color = C.accent;
        onTap = () => install(a);
      } else if (a.hasUpdate) {
        label = 'تحديث';
        color = C.gold;
        onTap = () => install(a);
      } else if (isSelf) {
        label = 'محدّث ✓';
        color = C.muted;
      } else {
        label = 'فتح';
        color = C.accent;
        onTap = () => _ch.invokeMethod('open', {'package': a.pkg});
      }
      action = Row(
        children: [
          Expanded(
            child: FilledButton(
              autofocus: autofocus,
              style: _btn(color),
              onPressed: onTap,
              child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
          if (a.installed && !isSelf) ...[
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'مسح',
              style: _iconBtn(),
              onPressed: () => _ch.invokeMethod('uninstall', {'package': a.pkg}),
              icon: const Icon(Icons.delete_outline_rounded, color: C.muted),
            ),
          ],
        ],
      );
    }

    return _glass(
      border: a.hasUpdate ? C.gold.withValues(alpha: 0.45) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  a.icon,
                  width: 64,
                  height: 64,
                  errorBuilder: (_, __, ___) => Container(
                    width: 64,
                    height: 64,
                    color: C.glass,
                    child: const Icon(Icons.apps_rounded, color: C.muted),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    if (versionLine != null)
                      Text(
                        versionLine,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(fontSize: 12.5, color: a.hasUpdate ? C.gold : C.muted),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(a.description, style: const TextStyle(fontSize: 13.5, color: Colors.white70)),
          if (a.hasUpdate && a.notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'الجديد: ${a.notes.split('\n').first}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, color: C.gold),
            ),
          ],
          if (a.installed && !a.managed && !isSelf && silent) ...[
            const SizedBox(height: 6),
            const Text(
              'متسطب من برّه المتجر: أول تحديث هيطلب موافقتك، وبعد كده هيبقى أوتوماتيك.',
              style: TextStyle(fontSize: 11.5, color: C.muted),
            ),
          ],
          const Spacer(),
          const SizedBox(height: 14),
          action,
        ],
      ),
    );
  }

  Widget _glass({required Widget child, EdgeInsets? margin, Color? border}) => Container(
        margin: margin,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: C.glass,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border ?? C.border),
        ),
        child: child,
      );

  // الزرار وهو عليه الفوكس (ريموت التليفزيون) بيكبر وعليه إطار أبيض
  ButtonStyle _btn(Color color) => ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? Colors.white10 : color,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? C.muted : const Color(0xFF06121A),
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 14, horizontal: 20)),
        shape: const WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)))),
        side: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.focused) ? const BorderSide(color: Colors.white, width: 3) : BorderSide.none,
        ),
        textStyle: WidgetStatePropertyAll(GoogleFonts.cairo(fontSize: 16)),
      );

  ButtonStyle _iconBtn() => ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.focused) ? Colors.white24 : Colors.white10,
        ),
        side: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.focused) ? const BorderSide(color: Colors.white, width: 2) : BorderSide.none,
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(12)),
      );
}
