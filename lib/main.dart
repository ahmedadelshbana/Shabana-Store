// Shabana Store
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'discover.dart';
import 'downloads.dart';
import 'library.dart';
import 'l10n.dart';
import 'settings.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // أي خطأ غير متوقع: نسجّله بدل ما التطبيق يقفل أو تظهر شاشة حمرا
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    StoreCtl.logError(details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (e, st) {
    StoreCtl.logError(e, st);
    return true;
  };
  ErrorWidget.builder = (details) => Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(t('oops'), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF98A1AE))),
        ),
      );
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  StoreCtl.i.init();
  runApp(const StoreApp());
}

class StoreApp extends StatelessWidget {
  const StoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([lang, themeName, motionPref, isTv]),
      builder: (_, __) => MaterialApp(
        title: 'Shabana Store',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: messengerKey,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: switch (themeName.value) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        },
        themeAnimationDuration: const Duration(milliseconds: 350),
        locale: Locale(lang.value),
        supportedLocales: const [Locale('en'), Locale('ar')],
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
        builder: (context, child) {
          final dark = Theme.of(context).brightness == Brightness.dark;
          // على التليفزيون: الخط أكبر 1.3 مرة علشان يتقري من بعيد
          final mq = MediaQuery.of(context);
          if (isTv.value) {
            child = MediaQuery(data: mq.copyWith(textScaler: const TextScaler.linear(1.3)), child: child!);
          }
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Colors.transparent,
              statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
              statusBarBrightness: dark ? Brightness.dark : Brightness.light,
              systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            ),
            child: child!,
          );
        },
        home: const Shell(),
      ),
    );
  }
}

/// الهيكل: شريط تحت للموبايل (Google Play / One UI)، وشريط جانبي للتليفزيون والتابلت
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int get tab => shellTab.value;

  static const _pages = [DiscoverPage(), LibraryPage(), DownloadsPage(), SettingsPage()];

  @override
  void initState() {
    super.initState();
    shellTab.addListener(_onTab);
  }

  void _onTab() => setState(() {});

  @override
  void dispose() {
    shellTab.removeListener(_onTab);
    super.dispose();
  }

  void _go(int i) => shellTab.value = i;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 900;
    final p = context.p;
    final body = AnimatedSwitcher(
      duration: Duration(milliseconds: context.reduceMotion ? 0 : 320),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.985, end: 1.0).animate(a), child: child),
      ),
      child: KeyedSubtree(key: ValueKey(tab), child: _pages[tab]),
    );

    final dark = p.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
      extendBody: true,
      body: ListenableBuilder(
        listenable: StoreCtl.i,
        builder: (context, _) {
          final n = StoreCtl.i.updates.length;
          final d = StoreCtl.i.activeDownloads.length;
          final items = [
            (Icons.explore_outlined, Icons.explore_rounded, t('discover'), 0),
            (Icons.apps_outlined, Icons.apps_rounded, t('library'), n),
            (Icons.download_outlined, Icons.download_rounded, t('downloadsTab'), d),
            (Icons.settings_outlined, Icons.settings_rounded, t('settings'), 0),
          ];
          if (wide) {
            return Row(children: [
              _SideRail(items: items, index: tab, onTap: _go),
              VerticalDivider(width: 1, thickness: 0.6, color: p.line),
              Expanded(child: body),
            ]);
          }
          return Stack(children: [
            Positioned.fill(child: body),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _BottomBar(items: items, index: tab, onTap: _go),
            ),
          ]);
        },
      ),
    ),
    );
  }
}

typedef _NavItem = (IconData, IconData, String, int);

class _BottomBar extends StatelessWidget {
  final List<_NavItem> items;
  final int index;
  final ValueChanged<int> onTap;
  const _BottomBar({required this.items, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          padding: EdgeInsets.fromLTRB(12, 8, 12, bottom + 8),
          decoration: BoxDecoration(
            color: p.surface.withValues(alpha: 0.86),
            border: Border(top: BorderSide(color: p.line, width: 0.6)),
          ),
          child: Row(children: [
            for (var i = 0; i < items.length; i++)
              Expanded(child: _NavButton(item: items[i], selected: i == index, onTap: () => onTap(i))),
          ]),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;
  final bool vertical;
  const _NavButton({required this.item, required this.selected, required this.onTap, this.vertical = true});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final color = selected ? p.accent : p.text2;
    final icon = Stack(clipBehavior: Clip.none, children: [
      AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(horizontal: selected ? 18 : 12, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? p.accent.withValues(alpha: p.dark ? 0.18 : 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
          child: Icon(selected ? item.$2 : item.$1, key: ValueKey(selected), color: color, size: 23),
        ),
      ),
      if (item.$4 > 0) PositionedDirectional(top: -4, end: 4, child: CountBadge(item.$4)),
    ]);
    final label = Text(
      item.$3,
      style: T.caption.copyWith(color: color, fontWeight: selected ? FontWeight.w700 : FontWeight.w500),
    );
    return Pressable(
      onTap: onTap,
      radius: 20,
      focusScale: 1.05,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
        child: vertical
            ? Column(mainAxisSize: MainAxisSize.min, children: [icon, const SizedBox(height: 4), label])
            : Row(children: [icon, const SizedBox(width: 8), Expanded(child: label)]),
      ),
    );
  }
}

class _SideRail extends StatelessWidget {
  final List<_NavItem> items;
  final int index;
  final ValueChanged<int> onTap;
  const _SideRail({required this.items, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Container(
      width: 220,
      color: p.surface,
      padding: EdgeInsets.fromLTRB(14, MediaQuery.paddingOf(context).top + 22, 14, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(11), child: Image.asset('assets/logo.png', width: 38, height: 38)),
            const SizedBox(width: 10),
            const Expanded(child: Text('Shabana Store', style: T.headline)),
          ]),
          const SizedBox(height: 28),
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _NavButton(
                item: items[i],
                selected: i == index,
                vertical: false,
                onTap: () => onTap(i),
              ),
            ),
        ],
      ),
    );
  }
}
