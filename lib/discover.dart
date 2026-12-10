import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_row.dart';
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
        final featured = [...s.apps.where((a) => a.apkUrl != null && !a.isSelf)]
          ..sort((a, b) => (b.hasUpdate ? 1 : 0) - (a.hasUpdate ? 1 : 0));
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
                padding: EdgeInsets.fromLTRB(sidePad(w), 8, sidePad(w), 120),
                sliver: SliverList.list(children: [
                  if (!s.canInstall) const Reveal(child: PermissionCard()),
                  if (s.error != null && s.apps.isEmpty)
                    ErrorState(detail: s.error!)
                  else if (!s.loaded)
                    const _Loading()
                  else ...[
                    if (featured.isNotEmpty) Reveal(child: FeaturedCarousel(apps: featured)),
                    if (s.updates.isNotEmpty) Reveal(index: 1, child: UpdatesBanner(count: s.updates.length)),
                    Reveal(index: 2, child: SectionHeader(t('allApps'))),
                    Reveal(
                      index: 3,
                      child: Group(indent: 88, children: [for (final a in s.apps) AppRow(app: a)]),
                    ),
                    const SizedBox(height: 18),
                    const Reveal(index: 4, child: AutoStatusLine()),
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

/// الكروت الكبيرة اللي بتلف لوحدها (زي Today في App Store)
class FeaturedCarousel extends StatefulWidget {
  final List<AppItem> apps;
  const FeaturedCarousel({super.key, required this.apps});
  @override
  State<FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<FeaturedCarousel> {
  PageController? ctrl;
  double fraction = 0;
  Timer? timer;
  int page = 0;
  bool hold = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final w = MediaQuery.sizeOf(context).width;
    final f = w > 1000 ? 0.5 : (w > 640 ? 0.72 : 0.9);
    if (f != fraction) {
      fraction = f;
      ctrl?.dispose();
      ctrl = PageController(viewportFraction: f, initialPage: page);
    }
    timer ??= Timer.periodic(const Duration(seconds: 6), (_) => _next());
  }

  void _next() {
    if (hold || !mounted || widget.apps.length < 2 || !(ctrl?.hasClients ?? false)) return;
    final n = (page + 1) % widget.apps.length;
    ctrl!.animateToPage(n, duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
  }

  @override
  void dispose() {
    timer?.cancel();
    ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final h = w > 640 ? 250.0 : 228.0;
    final p = context.p;
    return Column(
      children: [
        SizedBox(
          height: h,
          child: Listener(
            onPointerDown: (_) => hold = true,
            onPointerUp: (_) => hold = false,
            child: PageView.builder(
              controller: ctrl,
              padEnds: widget.apps.length > 1,
              itemCount: widget.apps.length,
              onPageChanged: (i) => setState(() => page = i),
              itemBuilder: (context, i) => AnimatedBuilder(
                animation: ctrl!,
                builder: (context, child) {
                  double d = 0;
                  if (ctrl!.hasClients && ctrl!.position.haveDimensions) {
                    d = ((ctrl!.page ?? page.toDouble()) - i).abs().clamp(0.0, 1.0);
                  } else {
                    d = i == page ? 0 : 1;
                  }
                  return Transform.scale(scale: 1 - 0.06 * d, child: Opacity(opacity: 1 - 0.35 * d, child: child));
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: FeatureCard(
                    app: widget.apps[i],
                    onFocus: (f) {
                      hold = f;
                      if (f && i != page) {
                        ctrl!.animateToPage(i, duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic);
                      }
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        if (widget.apps.length > 1) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.apps.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == page ? 20 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == page ? p.text : p.text3.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class FeatureCard extends StatelessWidget {
  final AppItem app;
  final ValueChanged<bool>? onFocus;
  const FeatureCard({super.key, required this.app, this.onFocus});

  @override
  Widget build(BuildContext context) {
    final c = app.color;
    final act = AppAction.of(app);
    final busy = StoreCtl.i.busy[app.pkg];
    final deep = Color.lerp(c, Colors.black, 0.62)!;
    return Pressable(
      onTap: () => openDetails(context, app),
      onFocus: onFocus,
      radius: 26,
      focusScale: 1.02,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [deep, Color.lerp(c, Colors.black, 0.25)!],
          ),
          boxShadow: [BoxShadow(color: c.withValues(alpha: 0.25), blurRadius: 24, offset: const Offset(0, 10))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // أيقونة كبيرة في الخلفية
            PositionedDirectional(
              end: -30,
              top: -20,
              child: Transform.rotate(
                angle: -0.18,
                child: Opacity(opacity: 0.22, child: AppIcon(app: app, size: 190, hero: false, shadow: false)),
              ),
            ),
            // لمعة خفيفة
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white.withValues(alpha: 0.06), Colors.black.withValues(alpha: 0.28)],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (app.hasUpdate ? t('updateReady') : (app.installed ? t('featured') : t('newApp'))),
                    style: T.eyebrow.copyWith(color: app.hasUpdate ? const Color(0xFFFFD98A) : Colors.white70),
                  ),
                  const SizedBox(height: 6),
                  Text(app.name, style: T.title.copyWith(color: Colors.white, fontSize: 22)),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: 300,
                    child: Text(
                      app.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: T.sub.copyWith(color: Colors.white.withValues(alpha: 0.82)),
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      AppIcon(app: app, size: 44, hero: false),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(app.name, style: T.headline.copyWith(color: Colors.white, fontSize: 14)),
                            Text(
                              [app.versionName, app.sizeText].where((e) => e.isNotEmpty).join(' · '),
                              textDirection: TextDirection.ltr,
                              style: T.caption.copyWith(color: Colors.white60),
                            ),
                          ],
                        ),
                      ),
                      _WhiteCapsule(label: act.label, onTap: act.onTap, busy: busy, color: c),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WhiteCapsule extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Busy? busy;
  final Color color;
  const _WhiteCapsule({required this.label, this.onTap, this.busy, required this.color});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        // دايرة التقدّم والزرار بلون أبيض فوق الكارت الملوّن
        brightness: Brightness.dark,
      ),
      child: CapsuleButton(
        label: label,
        onTap: onTap,
        busy: busy,
        primary: true,
        color: Colors.white,
        width: 84,
      ),
    );
  }
}

/// كارت "فيه تحديثات" (زي Google Play)
class UpdatesBanner extends StatelessWidget {
  final int count;
  const UpdatesBanner({super.key, required this.count});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final s = StoreCtl.i;
    final names = s.updates.map((a) => a.name).join(', ');
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Group(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: p.gold.withValues(alpha: 0.16), shape: BoxShape.circle),
                child: Icon(Icons.system_update_rounded, color: p.gold, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(count == 1 ? t('oneUpdate') : t('updatesAvail', {'n': count}), style: T.headline),
                    Text(names, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.sub.copyWith(color: p.text2)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              CapsuleButton(
                label: t('updateAll'),
                color: p.gold,
                width: 108,
                busy: s.updatingAll ? const Busy('') : null,
                onTap: s.updateAll,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// سطر صغير تحت: التحديث التلقائي شغال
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
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(on ? Icons.autorenew_rounded : Icons.pause_circle_outline_rounded, size: 15, color: on ? p.accent : p.text3),
            const SizedBox(width: 6),
            Text(
              [on ? t('autoOnShort') : t('autoOffShort'), if (last != null) t('lastCheck', {'t': ago(last)})].join('  ·  '),
              style: T.caption.copyWith(color: p.text2),
            ),
          ],
        ),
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
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.accent.withValues(alpha: p.dark ? 0.14 : 0.09),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: p.accent.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.shield_outlined, color: p.accent, size: 28),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('permTitle'), style: T.headline),
                  const SizedBox(height: 2),
                  Text(t('permBody'), style: T.sub.copyWith(color: p.text2)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            CapsuleButton(label: t('enable'), autofocus: true, onTap: StoreCtl.i.openInstallSettings),
          ],
        ),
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
      child: Column(
        children: [
          Icon(Icons.cloud_off_rounded, size: 54, color: p.text3),
          const SizedBox(height: 14),
          Text(t('cantReach'), style: T.title),
          const SizedBox(height: 4),
          Text(t('cantReachSub'), style: T.sub.copyWith(color: p.text2)),
          const SizedBox(height: 18),
          CapsuleButton(label: t('retry'), width: 130, height: 40, autofocus: true, onTap: () => StoreCtl.i.load(refresh: true)),
        ],
      ),
    );
  }
}

class _Loading extends StatefulWidget {
  const _Loading();
  @override
  State<_Loading> createState() => _LoadingState();
}

class _LoadingState extends State<_Loading> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    Widget box(double h, double r) => Container(
          height: h,
          decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(r)),
        );
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(c),
      child: Column(children: [
        box(228, 26),
        const SizedBox(height: 40),
        box(260, 24),
      ]),
    );
  }
}
