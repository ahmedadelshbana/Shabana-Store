import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_row.dart';
import 'category.dart';
import 'l10n.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

double sidePad(double w) => math.max(16, (w - 1040) / 2);

class DiscoverPage extends StatelessWidget {
  const DiscoverPage({super.key});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return ListenableBuilder(
      listenable: StoreCtl.i,
      builder: (context, _) {
        final s = StoreCtl.i;
        final spotlight = [...s.apps.where((a) => a.apkUrl != null && !a.isSelf)]
          ..sort((a, b) => (b.hasUpdate ? 1 : 0) - (a.hasUpdate ? 1 : 0));
        final recent = [...s.apps.where((a) => a.date != null)]..sort((a, b) => b.date!.compareTo(a.date!));
        return RefreshIndicator(
          color: context.p.accent,
          edgeOffset: MediaQuery.paddingOf(context).top + 110,
          onRefresh: () => s.load(refresh: true),
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              LargeTitleHeader(
                eyebrow: todayLine(),
                title: t('discover'),
                trailing: ClipOval(child: Image.asset('assets/logo.png', width: 40, height: 40)),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(sidePad(w), 6, sidePad(w), 120),
                sliver: SliverList.list(children: [
                  Reveal(child: SearchPill(onTap: () {
                    shellTab.value = 1;
                    searchRequest.value++;
                  })),
                  const SizedBox(height: 14),
                  if (s.staleError != null && s.apps.isNotEmpty) const StaleBanner(),
                  if (!s.canInstall) const Reveal(child: PermissionCard()),
                  if (s.error != null && s.apps.isEmpty)
                    ErrorState(detail: s.error!)
                  else if (!s.loaded)
                    const _Loading()
                  else ...[
                    if (spotlight.isNotEmpty) Reveal(index: 1, child: Spotlight(apps: spotlight)),
                    if (s.updates.isNotEmpty) Reveal(index: 2, child: UpdatesBanner(count: s.updates.length)),
                    if (s.categories.isNotEmpty) ...[
                      Reveal(index: 3, child: SectionHeader(t('categories'))),
                      Reveal(index: 4, child: CategoryGrid(categories: s.categories)),
                    ],
                    if (recent.length > 1) ...[
                      Reveal(index: 5, child: SectionHeader(t('recentlyUpdated'))),
                      Reveal(index: 6, child: _RecentStrip(apps: recent)),
                    ],
                    Reveal(index: 7, child: SectionHeader(t('allApps'))),
                    Reveal(
                      index: 8,
                      child: Group(indent: 88, children: [for (final a in s.apps) AppRow(app: a)]),
                    ),
                    const SizedBox(height: 18),
                    const Reveal(index: 9, child: AutoStatusLine()),
                  ],
                ]),
              ),
            ],
          ),
        );
      },
    );
  }
}

class SearchPill extends StatelessWidget {
  final VoidCallback onTap;
  const SearchPill({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Pressable(
      onTap: onTap,
      radius: 14,
      focusScale: 1.01,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: p.tonal, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Icon(Icons.search_rounded, color: p.text3, size: 21),
          const SizedBox(width: 10),
          Text(t('searchApps'), style: T.body.copyWith(color: p.text3)),
        ]),
      ),
    );
  }
}

/// كارت كبير للتطبيقات المميزة: بيتحرك بس لما تسحب (من غير لف تلقائي)
class Spotlight extends StatefulWidget {
  final List<AppItem> apps;
  const Spotlight({super.key, required this.apps});
  @override
  State<Spotlight> createState() => _SpotlightState();
}

class _SpotlightState extends State<Spotlight> {
  PageController? ctrl;
  double fraction = 0;
  int page = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final w = MediaQuery.sizeOf(context).width;
    final f = widget.apps.length == 1 ? 1.0 : (w > 1000 ? 0.5 : (w > 640 ? 0.72 : 0.92));
    if (f != fraction) {
      fraction = f;
      ctrl?.dispose();
      ctrl = PageController(viewportFraction: f, initialPage: page);
    }
  }

  @override
  void dispose() {
    ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final h = w > 640 ? 250.0 : 226.0;
    final p = context.p;
    final still = context.reduceMotion;
    return Column(children: [
      SizedBox(
        height: h,
        child: PageView.builder(
          controller: ctrl,
          padEnds: widget.apps.length > 1,
          itemCount: widget.apps.length,
          onPageChanged: (i) => setState(() => page = i),
          itemBuilder: (context, i) => AnimatedBuilder(
            animation: ctrl!,
            builder: (context, child) {
              var d = i == page ? 0.0 : 1.0;
              if (!still && ctrl!.hasClients && ctrl!.position.haveDimensions) {
                d = ((ctrl!.page ?? page.toDouble()) - i).abs().clamp(0.0, 1.0);
              }
              return Transform.scale(scale: 1 - 0.05 * d, child: Opacity(opacity: 1 - 0.3 * d, child: child));
            },
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.apps.length > 1 ? 6 : 0),
              child: SpotlightCard(
                app: widget.apps[i],
                onFocus: (f) {
                  if (f && i != page) {
                    ctrl!.animateToPage(i, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
                  }
                },
              ),
            ),
          ),
        ),
      ),
      if (widget.apps.length > 1) ...[
        const SizedBox(height: 11),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < widget.apps.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == page ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: i == page ? p.text : p.text3.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ]),
      ],
    ]);
  }
}

class SpotlightCard extends StatelessWidget {
  final AppItem app;
  final ValueChanged<bool>? onFocus;
  const SpotlightCard({super.key, required this.app, this.onFocus});

  @override
  Widget build(BuildContext context) {
    final c = app.color;
    final act = AppAction.of(app);
    final busy = StoreCtl.i.busyOf(app.pkg);
    final c2 = StoreCtl.i.categoryOf(app.category)?.color ?? const Color(0xFF8C7CF0);
    return Pressable(
      onTap: () => openDetails(context, app),
      onFocus: onFocus,
      radius: 26,
      focusScale: 1.02,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          color: Color.lerp(c, Colors.black, 0.7),
          boxShadow: [BoxShadow(color: c.withValues(alpha: 0.22), blurRadius: 26, offset: const Offset(0, 12))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          // تدرّج ثابت بلون التطبيق ولون التصنيف
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.8, -0.9),
                  radius: 1.1,
                  colors: [c.withValues(alpha: 0.75), c.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-1, 1),
                  radius: 1.0,
                  colors: [c2.withValues(alpha: 0.55), c2.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
          PositionedDirectional(
            end: -28,
            top: -22,
            child: Transform.rotate(
              angle: -0.2,
              child: Opacity(opacity: 0.2, child: AppIcon(app: app, size: 176, hero: false, shadow: false)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                app.hasUpdate ? t('updateReady') : (app.installed ? t('spotlight') : t('newApp')),
                style: T.eyebrow.copyWith(color: app.hasUpdate ? const Color(0xFFFFD98A) : Colors.white70),
              ),
              const SizedBox(height: 6),
              Text(app.name, style: T.title.copyWith(color: Colors.white, fontSize: 21)),
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Text(app.tagline,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: T.sub.copyWith(color: Colors.white.withValues(alpha: 0.85))),
              ),
              const Spacer(),
              Row(children: [
                AppIcon(app: app, size: 42, hero: false),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(app.name, style: T.headline.copyWith(color: Colors.white, fontSize: 13.5)),
                    Text(
                      busy != null
                          ? (busy.progress != null && busy.progress! > 0 ? '${busy.label} · ${busy.progress}%' : busy.label)
                          : [app.versionName, app.sizeText].where((e) => e.isNotEmpty).join(' · '),
                      style: T.caption.copyWith(color: busy != null ? Colors.white : Colors.white60,
                          fontWeight: busy != null ? FontWeight.w700 : FontWeight.w500),
                    ),
                  ]),
                ),
                Theme(
                  data: Theme.of(context).copyWith(brightness: Brightness.dark),
                  child: CapsuleButton(
                    label: act.label,
                    onTap: act.onTap,
                    onCancel: () => StoreCtl.i.cancel(app.pkg),
                    busy: busy,
                    color: Colors.white,
                    width: 84,
                  ),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// شبكة التصنيفات (زي Google Play / Galaxy Store)
class CategoryGrid extends StatelessWidget {
  final List<Category> categories;
  const CategoryGrid({super.key, required this.categories});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth > 900 ? 4 : (c.maxWidth > 560 ? 3 : 2);
      const gap = 10.0;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(spacing: gap, runSpacing: gap, children: [
        for (final cat in categories) SizedBox(width: w, child: CategoryTile(cat: cat)),
      ]);
    });
  }
}

class CategoryTile extends StatelessWidget {
  final Category cat;
  const CategoryTile({super.key, required this.cat});

  @override
  Widget build(BuildContext context) {
    final n = StoreCtl.i.inCategory(cat.id).length;
    final deep = Color.lerp(cat.color, Colors.black, 0.35)!;
    return Pressable(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryPage(category: cat))),
      radius: 20,
      focusScale: 1.04,
      child: Container(
        height: 82,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [cat.color, deep],
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          PositionedDirectional(
            end: -8,
            bottom: -14,
            child: Hero(
              tag: 'cat-${cat.id}',
              child: Icon(catIcon(cat.icon), size: 72, color: Colors.white.withValues(alpha: 0.25)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(13),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cat.name, style: T.headline.copyWith(color: Colors.white, fontSize: 14)),
              const Spacer(),
              Text(
                n == 0 ? t('comingSoon') : (n == 1 ? t('oneApp') : t('appsCount', {'n': n})),
                style: T.caption.copyWith(color: Colors.white.withValues(alpha: 0.85)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// شريط أفقي لآخر التطبيقات اللي اتحدّثت (زي Google Play)
class _RecentStrip extends StatelessWidget {
  final List<AppItem> apps;
  const _RecentStrip({required this.apps});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return SizedBox(
      height: 168,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: apps.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final a = apps[i];
          return SizedBox(
            width: 118,
            child: Pressable(
              onTap: () => openDetails(context, a),
              radius: 20,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(20)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AppIcon(app: a, size: 64, hero: false),
                  const SizedBox(height: 10),
                  Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.headline.copyWith(fontSize: 13)),
                  Text(a.versionName, textDirection: TextDirection.ltr, style: T.caption.copyWith(color: p.text3)),
                  const Spacer(),
                  if (a.date != null) Text(ago(a.date!), style: T.caption.copyWith(color: p.text2)),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// كارت "فيه تحديثات": بيبيّن التقدّم الكلي وقت "حدّث الكل"
class UpdatesBanner extends StatelessWidget {
  final int count;
  const UpdatesBanner({super.key, required this.count});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final s = StoreCtl.i;
    final names = s.updates.map((a) => a.name).join(', ');
    final act = s.activeDownloads;
    final total = act.isEmpty ? 0.0 : act.map((d) => (d.progress ?? 0) / 100).reduce((a, b) => a + b) / act.length;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Container(
        decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(22)),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          if (s.updatingAll)
            Positioned.fill(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: total),
                  duration: const Duration(milliseconds: 400),
                  builder: (_, v, __) => FractionallySizedBox(
                    widthFactor: v.clamp(0.0, 1.0),
                    child: Container(color: p.gold.withValues(alpha: 0.12)),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: p.gold.withValues(alpha: 0.16), shape: BoxShape.circle),
                child: Icon(Icons.system_update_rounded, color: p.gold, size: 21),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(count == 1 ? t('oneUpdate') : t('updatesAvail', {'n': count}), style: T.headline),
                  Text(names, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.sub.copyWith(color: p.text2)),
                ]),
              ),
              const SizedBox(width: 10),
              CapsuleButton(
                label: t('updateAll'),
                color: p.gold,
                width: 108,
                busy: s.updatingAll ? Busy('', (total * 100).round()) : null,
                onTap: s.updateAll,
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// شريط: آخر محاولة تحديث فشلت والبيانات المعروضة قديمة
class StaleBanner extends StatelessWidget {
  const StaleBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final s = StoreCtl.i;
    final when = s.lastChecked == null ? '—' : ago(s.lastChecked!);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: p.danger.withValues(alpha: p.dark ? 0.16 : 0.09),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(children: [
          Icon(Icons.cloud_off_rounded, size: 19, color: p.danger),
          const SizedBox(width: 10),
          Expanded(child: Text(t('staleBanner', {'t': when}), style: T.sub.copyWith(color: p.text))),
          CapsuleButton(label: t('retry'), primary: false, width: 92, onTap: () => s.load(refresh: true)),
        ]),
      ),
    );
  }
}

class AutoStatusLine extends StatelessWidget {
  const AutoStatusLine({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final s = StoreCtl.i;
    final on = s.settings['auto'] == true;
    final last = s.lastChecked;
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: p.tonal, borderRadius: BorderRadius.circular(30)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(on ? Icons.autorenew_rounded : Icons.pause_circle_outline_rounded, size: 15, color: on ? p.accent : p.text3),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              [on ? t('autoOnShort') : t('autoOffShort'), if (last != null) t('lastCheck', {'t': ago(last)})].join('  ·  '),
              style: T.caption.copyWith(color: p.text2),
            ),
          ),
        ]),
      ),
    );
  }
}

class PermissionCard extends StatelessWidget {
  const PermissionCard({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: p.accent.withValues(alpha: p.dark ? 0.14 : 0.09),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: p.accent.withValues(alpha: 0.35)),
        ),
        child: Row(children: [
          Icon(Icons.shield_outlined, color: p.accent, size: 26),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('permTitle'), style: T.headline),
              const SizedBox(height: 2),
              Text(t('permBody'), style: T.sub.copyWith(color: p.text2)),
            ]),
          ),
          const SizedBox(width: 10),
          CapsuleButton(label: t('enable'), autofocus: true, onTap: StoreCtl.i.openInstallSettings),
        ]),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  final String detail;
  const ErrorState({super.key, required this.detail});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(children: [
        Icon(Icons.cloud_off_rounded, size: 52, color: p.text3),
        const SizedBox(height: 14),
        Text(t('cantReach'), style: T.title),
        const SizedBox(height: 4),
        Text(t('cantReachSub'), style: T.sub.copyWith(color: p.text2)),
        if (detail.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(detail, textAlign: TextAlign.center, style: T.caption.copyWith(color: p.text3)),
        ],
        const SizedBox(height: 18),
        CapsuleButton(
            label: t('retry'), width: 130, height: 40, autofocus: true, onTap: () => StoreCtl.i.load(refresh: true)),
      ]),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    Widget box(double h, double r) =>
        Container(height: h, decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(r)));
    return Column(children: [
      box(226, 26),
      const SizedBox(height: 36),
      Row(children: [Expanded(child: box(82, 20)), const SizedBox(width: 10), Expanded(child: box(82, 20))]),
      const SizedBox(height: 36),
      box(240, 24),
    ]);
  }
}
