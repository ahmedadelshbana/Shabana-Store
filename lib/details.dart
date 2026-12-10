import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'home.dart';
import 'l10n.dart';
import 'store.dart';
import 'ui.dart';

class DetailsPage extends StatefulWidget {
  final AppItem app;
  const DetailsPage({super.key, required this.app});
  @override
  State<DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<DetailsPage> {
  List<Release>? releases;

  @override
  void initState() {
    super.initState();
    StoreCtl.i.history(widget.app).then((r) {
      if (mounted) setState(() => releases = r);
    });
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final pad = w > 900 ? 56.0 : (w > 600 ? 32.0 : 18.0);
    final wide = w > 900;
    return Scaffold(
      body: AnimatedBg(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: StoreCtl.i,
            builder: (context, _) {
              // النسخة الأحدث من نفس التطبيق بعد أي تحديث
              final app = StoreCtl.i.apps.firstWhere((a) => a.id == widget.app.id, orElse: () => widget.app);
              final head = _head(context, app);
              final body = _body(app);
              return ListView(
                padding: EdgeInsets.fromLTRB(pad, 10, pad, 40),
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: RoundBtn(
                      icon: isEn ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 380, child: head),
                        const SizedBox(width: 32),
                        Expanded(child: body),
                      ],
                    )
                  else ...[
                    head,
                    const SizedBox(height: 8),
                    body,
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _head(BuildContext context, AppItem app) {
    final s = StoreCtl.i;
    final act = PrimaryAction.of(app);
    final b = s.busy[app.pkg];
    return Column(
      children: [
        AppIcon(app: app, size: 132, glow: true),
        const SizedBox(height: 16),
        Text(app.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900))
            .animate()
            .fadeIn(delay: 150.ms)
            .slideY(begin: 0.3),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            if (app.installed) Pill('${t('installed')} ${app.installedName ?? ''}', color: C.muted, icon: Icons.phone_android_rounded),
            if (app.apkUrl != null)
              Pill('${t('available')} ${app.versionName}',
                  color: app.hasUpdate ? C.gold : C.accent, icon: Icons.new_releases_outlined),
            if (app.sizeText.isNotEmpty) Pill(app.sizeText, icon: Icons.sd_storage_outlined),
            if (app.date != null) Pill(ago(app.date!), icon: Icons.schedule_rounded),
            if (app.installed && app.managed && !app.isSelf)
              Pill(t('autoBadge'), color: C.accent, icon: Icons.autorenew_rounded),
          ],
        ).animate().fadeIn(delay: 250.ms),
        const SizedBox(height: 22),
        AnimatedSwitcher(
          duration: 300.ms,
          child: SizedBox(
            key: ValueKey('${b?.label}${act.label}'),
            width: double.infinity,
            child: ActionBtn(
              label: act.label,
              icon: act.icon,
              color: act.color,
              busy: b,
              autofocus: true,
              onTap: act.onTap,
            ),
          ),
        ).animate().fadeIn(delay: 320.ms).slideY(begin: 0.3),
        if (b == null && app.installed && !app.isSelf) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              if (app.hasUpdate) ...[
                Expanded(
                  child: ActionBtn(
                    label: t('open'),
                    icon: Icons.play_arrow_rounded,
                    color: app.color,
                    outline: true,
                    compact: true,
                    onTap: () => s.open(app),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: ActionBtn(
                  label: t('uninstall'),
                  icon: Icons.delete_outline_rounded,
                  color: const Color(0xFFE88A7A),
                  outline: true,
                  compact: true,
                  onTap: () => s.uninstall(app),
                ),
              ),
            ],
          ).animate().fadeIn(delay: 380.ms),
        ],
        if (app.installed && !app.managed && !app.isSelf && s.silent) ...[
          const SizedBox(height: 12),
          Text(t('outsideInstall'), textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 12.5)),
        ],
      ],
    );
  }

  Widget _body(AppItem app) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(t('about')),
        Glass(
          child: Text(app.description, style: const TextStyle(fontSize: 15, height: 1.7, color: Colors.white)),
        ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1),
        SectionTitle(t('history')),
        if (releases == null)
          const Skeleton(height: 90)
        else if (releases!.isEmpty)
          Text(t('noNotes'), style: const TextStyle(color: C.muted))
        else
          for (var i = 0; i < releases!.length; i++)
            _ReleaseTile(r: releases![i], first: i == 0, last: i == releases!.length - 1, color: app.color)
                .animate(delay: (80 * i).ms)
                .fadeIn(duration: 350.ms)
                .slideX(begin: isEn ? 0.08 : -0.08),
      ],
    );
  }
}

/// سطر في الخط الزمني للنسخ
class _ReleaseTile extends StatelessWidget {
  final Release r;
  final bool first, last;
  final Color color;
  const _ReleaseTile({required this.r, required this.first, required this.last, required this.color});

  @override
  Widget build(BuildContext context) {
    final notes = r.notes.isEmpty ? t('noNotes') : r.notes;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 26,
            child: Column(
              children: [
                Container(width: 2, height: 14, color: first ? Colors.transparent : C.border),
                Container(
                  width: first ? 14 : 10,
                  height: first ? 14 : 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: first ? color : C.muted.withValues(alpha: 0.5),
                    boxShadow: first ? [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 10)] : null,
                  ),
                ),
                Expanded(child: Container(width: 2, color: last ? Colors.transparent : C.border)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        r.version.isEmpty ? '#${r.code}' : r.version,
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: first ? color : Colors.white),
                      ),
                      const SizedBox(width: 8),
                      Text('build ${r.code}', style: const TextStyle(color: C.muted, fontSize: 11.5)),
                      const Spacer(),
                      if (r.date != null) Text(ago(r.date!), style: const TextStyle(color: C.muted, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    notes.split('\n').where((l) => l.trim().isNotEmpty && !l.startsWith('Co-Authored') && !l.startsWith('Claude-Session')).join('\n'),
                    style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.55),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
