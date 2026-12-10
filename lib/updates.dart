import 'package:flutter/material.dart';

import 'app_row.dart';
import 'discover.dart';
import 'l10n.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

class UpdatesPage extends StatefulWidget {
  const UpdatesPage({super.key});
  @override
  State<UpdatesPage> createState() => _UpdatesPageState();
}

class _UpdatesPageState extends State<UpdatesPage> {
  List<Map<String, dynamic>> log = [];

  @override
  void initState() {
    super.initState();
    _loadLog();
    StoreCtl.i.addListener(_loadLog);
  }

  @override
  void dispose() {
    StoreCtl.i.removeListener(_loadLog);
    super.dispose();
  }

  Future<void> _loadLog() async {
    final l = await StoreCtl.i.log();
    if (mounted && l.length != log.length) setState(() => log = l);
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final p = context.p;
    return ListenableBuilder(
      listenable: StoreCtl.i,
      builder: (context, _) {
        final s = StoreCtl.i;
        final ups = s.updates;
        final installed = s.apps.where((a) => a.installed && !a.hasUpdate).toList();
        return RefreshIndicator(
          color: p.accent,
          edgeOffset: MediaQuery.paddingOf(context).top + 100,
          onRefresh: () => s.load(refresh: true),
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              LargeTitleHeader(title: t('updates')),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(sidePad(w), 8, sidePad(w), 120),
                sliver: SliverList.list(children: [
                  const Reveal(child: AutoUpdateCard()),
                  if (ups.isNotEmpty) ...[
                    Reveal(
                      index: 1,
                      child: SectionHeader(
                        '${t('pending')} · ${ups.length}',
                        trailing: CapsuleButton(
                          label: t('updateAll'),
                          color: p.gold,
                          width: 108,
                          busy: s.updatingAll ? const Busy('') : null,
                          onTap: s.updateAll,
                        ),
                      ),
                    ),
                    Reveal(
                      index: 2,
                      child: Group(indent: 88, children: [for (final a in ups) AppRow(app: a, showNotes: true)]),
                    ),
                  ],
                  if (installed.isNotEmpty) ...[
                    Reveal(index: 3, child: SectionHeader(t('yourApps'))),
                    Reveal(
                      index: 4,
                      child: Group(indent: 88, children: [for (final a in installed) AppRow(app: a)]),
                    ),
                  ],
                  Reveal(index: 5, child: SectionHeader(t('recentlyUpdated'))),
                  Reveal(
                    index: 6,
                    child: Group(
                      indent: 54,
                      children: log.isEmpty
                          ? [
                              Padding(
                                padding: const EdgeInsets.all(18),
                                child: Text(t('noRecent'), style: T.sub.copyWith(color: p.text2)),
                              ),
                            ]
                          : [
                              for (final e in log.take(12))
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 26,
                                        height: 26,
                                        decoration: BoxDecoration(
                                          color: (e['auto'] == true ? p.accent : p.text3).withValues(alpha: 0.14),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          e['auto'] == true ? Icons.autorenew_rounded : Icons.touch_app_rounded,
                                          size: 15,
                                          color: e['auto'] == true ? p.accent : p.text2,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text.rich(
                                          TextSpan(children: [
                                            TextSpan(text: '${e['name']}  ', style: T.headline.copyWith(fontSize: 14)),
                                            TextSpan(text: '${e['version'] ?? ''}', style: T.sub.copyWith(color: p.text2)),
                                          ]),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Text(
                                        '${e['auto'] == true ? t('auto') : t('manual')} · '
                                        '${ago(DateTime.fromMillisecondsSinceEpoch((e['time'] ?? 0) as int))}',
                                        style: T.caption.copyWith(color: p.text3),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                    ),
                  ),
                ]),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// الكارت الرئيسي: حالة التحديث التلقائي
class AutoUpdateCard extends StatefulWidget {
  const AutoUpdateCard({super.key});
  @override
  State<AutoUpdateCard> createState() => _AutoUpdateCardState();
}

class _AutoUpdateCardState extends State<AutoUpdateCard> with SingleTickerProviderStateMixin {
  late final AnimationController spin = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void dispose() {
    spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final s = StoreCtl.i;
    final on = s.settings['auto'] == true;
    final checking = s.loading;
    final shouldSpin = on && !context.reduceMotion;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (shouldSpin && !spin.isAnimating) spin.repeat();
      if (!shouldSpin && spin.isAnimating) spin.stop();
    });
    final c = on ? p.accent : p.text3;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [c.withValues(alpha: p.dark ? 0.22 : 0.16), c.withValues(alpha: p.dark ? 0.06 : 0.04)],
        ),
        border: Border.all(color: c.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: c.withValues(alpha: 0.18), shape: BoxShape.circle),
                child: RotationTransition(
                  turns: spin,
                  child: Icon(on ? Icons.autorenew_rounded : Icons.pause_rounded, color: c, size: 28),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(on ? t('autoOnShort') : t('autoOffShort'), style: T.title.copyWith(fontSize: 18)),
                    const SizedBox(height: 2),
                    Text(
                      on ? t('autoEvery', {'h': s.settings['interval'] ?? 1}) : t('autoDisabled'),
                      style: T.sub.copyWith(color: p.text2),
                    ),
                  ],
                ),
              ),
              Pressable(
                onTap: () => s.setSetting('auto', !on),
                radius: 20,
                child: IgnorePointer(child: ExcludeFocus(child: Switch(value: on, onChanged: (_) {}))),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: c.withValues(alpha: 0.25)),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(s.silent ? Icons.bolt_rounded : Icons.touch_app_outlined, size: 16, color: p.text2),
              const SizedBox(width: 6),
              Expanded(
                child: Text(s.silent ? t('silentNote') : t('tapNote'), style: T.caption.copyWith(color: p.text2)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 16, color: p.text2),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s.lastChecked == null ? t('never') : t('lastCheck', {'t': ago(s.lastChecked!)}),
                  style: T.caption.copyWith(color: p.text2),
                ),
              ),
              CapsuleButton(
                label: t('checkNow'),
                primary: false,
                width: 118,
                busy: checking ? const Busy('') : null,
                onTap: s.checkNow,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
