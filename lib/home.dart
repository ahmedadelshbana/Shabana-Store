import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'details.dart';
import 'l10n.dart';
import 'settings.dart';
import 'store.dart';
import 'ui.dart';

/// الزرار الرئيسي لأي تطبيق (تثبيت / تحديث / فتح)
class PrimaryAction {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  const PrimaryAction(this.label, this.icon, this.color, this.onTap);

  static PrimaryAction of(AppItem a) {
    final s = StoreCtl.i;
    if (a.apkUrl == null) return PrimaryAction(t('soon'), Icons.schedule_rounded, C.muted, null);
    if (!a.installed) return PrimaryAction(t('install'), Icons.download_rounded, C.accent, () => s.install(a));
    if (a.hasUpdate) return PrimaryAction(t('update'), Icons.system_update_alt_rounded, C.gold, () => s.install(a));
    if (a.isSelf) return PrimaryAction(t('upToDate'), Icons.check_rounded, C.muted, null);
    return PrimaryAction(t('open'), Icons.play_arrow_rounded, a.color, () => s.open(a));
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final pad = w > 900 ? 48.0 : (w > 600 ? 32.0 : 18.0);
    return Scaffold(
      body: AnimatedBg(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: StoreCtl.i,
            builder: (context, _) {
              final s = StoreCtl.i;
              return RefreshIndicator(
                color: C.accent,
                backgroundColor: C.bg2,
                onRefresh: () => s.load(refresh: true),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(pad, 14, pad, 40),
                  children: [
                    const _Header(),
                    const SizedBox(height: 22),
                    if (!s.canInstall) const _PermissionCard(),
                    if (s.error != null)
                      _ErrorBox(s.error!)
                    else if (!s.loaded)
                      ..._skeletons(w)
                    else ...[
                      _StatusHero(key: ValueKey(s.updates.length)),
                      if (!s.silent)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Row(children: [
                            const Icon(Icons.info_outline_rounded, size: 16, color: C.muted),
                            const SizedBox(width: 8),
                            Expanded(child: Text(t('oldAndroid'), style: const TextStyle(color: C.muted, fontSize: 12.5))),
                          ]),
                        ),
                      SectionTitle(t('myApps'), trailing: Text('${s.apps.length}', style: const TextStyle(color: C.muted))),
                      _AppsGrid(width: w - pad * 2),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _skeletons(double w) => [
        const Skeleton(height: 120),
        const SizedBox(height: 26),
        for (var i = 0; i < 3; i++) ...[const Skeleton(), const SizedBox(height: 14)],
      ];
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final s = StoreCtl.i;
    final n = s.updates.length;
    String sub;
    if (s.loading) {
      sub = t('checking');
    } else if (n > 0) {
      sub = n == 1 ? t('oneUpdate') : t('updatesCount', {'n': n});
    } else if (s.lastChecked != null) {
      sub = t('lastCheck', {'t': ago(s.lastChecked!)});
    } else {
      sub = t('tagline');
    }
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.asset('assets/logo.png', width: 58, height: 58),
        )
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .moveY(begin: -2, end: 2, duration: 2600.ms, curve: Curves.easeInOut),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Shabana Store',
                  style: TextStyle(fontSize: 25, fontWeight: FontWeight.w900, letterSpacing: 0.3, height: 1.2)),
              AnimatedSwitcher(
                duration: 300.ms,
                child: Text(
                  sub,
                  key: ValueKey(sub),
                  style: TextStyle(color: n > 0 ? C.gold : C.muted, fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        RoundBtn(
          icon: Icons.refresh_rounded,
          tooltip: t('checkNow'),
          spinning: s.loading,
          onTap: s.loading ? null : () => s.load(refresh: true),
        ),
        const SizedBox(width: 8),
        RoundBtn(
          icon: Icons.tune_rounded,
          tooltip: t('settings'),
          onTap: () => Navigator.of(context).push(fadeRoute(const SettingsPage())),
        ),
      ],
    ).animate().fadeIn(duration: 500.ms).slideY(begin: -0.2, curve: Curves.easeOutCubic);
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Glass(
        border: C.gold.withValues(alpha: 0.6),
        child: Row(
          children: [
            const Icon(Icons.lock_open_rounded, color: C.gold, size: 30)
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .scale(begin: const Offset(1, 1), end: const Offset(1.15, 1.15), duration: 900.ms),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('permTitle'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  Text(t('permBody'), style: const TextStyle(color: Colors.white70, fontSize: 13)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ActionBtn(
              label: t('enable'),
              color: C.gold,
              compact: true,
              autofocus: true,
              onTap: StoreCtl.i.openInstallSettings,
            ),
          ],
        ),
      ).animate(onPlay: (c) => c.repeat()).shimmer(delay: 2.seconds, duration: 1500.ms, color: C.gold.withValues(alpha: 0.15)),
    );
  }
}

/// الكارت الكبير: فيه تحديثات ولا كله محدّث
class _StatusHero extends StatelessWidget {
  const _StatusHero({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreCtl.i;
    final ups = s.updates;
    final auto = s.settings['auto'] == true;

    if (ups.isEmpty) {
      return Glass(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [C.accent.withValues(alpha: 0.18), C.accent.withValues(alpha: 0.04)],
        ),
        border: C.accent.withValues(alpha: 0.35),
        child: Row(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(shape: BoxShape.circle, color: C.accent.withValues(alpha: 0.18)),
              child: const Icon(Icons.verified_rounded, color: C.accent, size: 34),
            ).animate().scale(duration: 700.ms, curve: Curves.elasticOut, begin: const Offset(0.4, 0.4)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('allUpToDate'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Row(children: [
                    Icon(auto ? Icons.autorenew_rounded : Icons.pause_circle_outline_rounded,
                        size: 16, color: auto ? C.accent : C.muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        auto ? t('autoOn', {'h': s.settings['interval'] ?? 3}) : t('autoOff'),
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ).animate().fadeIn(duration: 450.ms).slideY(begin: 0.1);
    }

    return Glass(
      gradient: LinearGradient(
        begin: AlignmentDirectional.topStart,
        end: AlignmentDirectional.bottomEnd,
        colors: [C.gold.withValues(alpha: 0.24), C.gold.withValues(alpha: 0.05)],
      ),
      border: C.gold.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: C.gold, size: 30)
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .rotate(begin: -0.04, end: 0.04, duration: 1200.ms)
                  .scale(begin: const Offset(0.92, 0.92), end: const Offset(1.08, 1.08), duration: 1200.ms),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  ups.length == 1 ? t('oneUpdate') : t('updatesCount', {'n': ups.length}),
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in ups)
                Pill('${a.name}  ${a.versionName}', color: C.gold, icon: Icons.arrow_upward_rounded),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ActionBtn(
              label: s.updatingAll ? t('updatingAll') : t('updateAll'),
              icon: Icons.system_update_alt_rounded,
              color: C.gold,
              autofocus: s.canInstall,
              busy: s.updatingAll ? Busy(t('updatingAll')) : null,
              onTap: s.updateAll,
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 450.ms).slideY(begin: 0.1).then().shimmer(duration: 1400.ms, color: C.gold.withValues(alpha: 0.2));
  }
}

class _AppsGrid extends StatelessWidget {
  final double width;
  const _AppsGrid({required this.width});

  @override
  Widget build(BuildContext context) {
    final apps = StoreCtl.i.apps;
    final cols = width > 1050 ? 3 : (width > 640 ? 2 : 1);
    const gap = 16.0;
    final cardW = (width - gap * (cols - 1)) / cols;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        for (var i = 0; i < apps.length; i++)
          SizedBox(
            width: cardW,
            child: AppCard(app: apps[i])
                .animate(delay: (90 * i).ms)
                .fadeIn(duration: 450.ms)
                .slideY(begin: 0.18, curve: Curves.easeOutCubic),
          ),
      ],
    );
  }
}

class AppCard extends StatelessWidget {
  final AppItem app;
  const AppCard({super.key, required this.app});

  @override
  Widget build(BuildContext context) {
    final s = StoreCtl.i;
    final b = s.busy[app.pkg];
    final act = PrimaryAction.of(app);

    String line;
    if (app.hasUpdate) {
      line = '${app.installedName} → ${app.versionName}';
    } else if (app.installed) {
      line = '${t('installed')} ${app.installedName ?? ''}';
    } else if (app.apkUrl != null) {
      line = '${app.versionName}${app.sizeText.isNotEmpty ? '  •  ${app.sizeText}' : ''}';
    } else {
      line = t('soon');
    }

    return Pressable(
      onTap: () => Navigator.of(context).push(fadeRoute(DetailsPage(app: app))),
      glow: app.color,
      radius: 24,
      borderColor: app.hasUpdate ? C.gold.withValues(alpha: 0.5) : null,
      child: Stack(
        children: [
          // توهج بلون التطبيق في الركن
          PositionedDirectional(
            top: -40,
            end: -40,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [app.color.withValues(alpha: 0.25), app.color.withValues(alpha: 0)]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppIcon(app: app, size: 68, glow: true),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(app.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.25)),
                          const SizedBox(height: 2),
                          Text(
                            line,
                            textDirection: TextDirection.ltr,
                            style: TextStyle(fontSize: 12.5, color: app.hasUpdate ? C.gold : C.muted),
                          ),
                          const SizedBox(height: 6),
                          Wrap(spacing: 6, runSpacing: 6, children: [
                            if (app.hasUpdate) Pill(t('newBadge'), color: C.gold),
                            if (app.installed && app.managed && !app.isSelf)
                              Pill(t('autoBadge'), color: C.accent, icon: Icons.autorenew_rounded),
                          ]),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  app.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, color: Colors.white70, height: 1.5),
                ),
                const SizedBox(height: 14),
                AnimatedSwitcher(
                  duration: 300.ms,
                  child: SizedBox(
                    key: ValueKey('${b?.label}${act.label}'),
                    width: double.infinity,
                    child: ActionBtn(
                      label: act.label,
                      icon: act.icon,
                      color: act.color,
                      compact: true,
                      busy: b,
                      onTap: act.onTap,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  final String msg;
  const _ErrorBox(this.msg);

  @override
  Widget build(BuildContext context) => Glass(
        child: Column(
          children: [
            const Icon(Icons.wifi_off_rounded, size: 46, color: C.muted)
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .fade(begin: 0.4, end: 1, duration: 1.seconds),
            const SizedBox(height: 10),
            Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 14),
            ActionBtn(
              label: t('retry'),
              icon: Icons.refresh_rounded,
              color: C.accent,
              autofocus: true,
              onTap: () => StoreCtl.i.load(refresh: true),
            ),
          ],
        ),
      ).animate().fadeIn();
}
