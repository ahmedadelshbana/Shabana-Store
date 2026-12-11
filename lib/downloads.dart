import 'package:flutter/material.dart';

import 'discover.dart';
import 'l10n.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

/// التنزيلات: الشغال دلوقتي (مع إلغاء)، اللي فشل (مع السبب وإعادة المحاولة)، واللي خلص
class DownloadsPage extends StatefulWidget {
  const DownloadsPage({super.key});
  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends State<DownloadsPage> {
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
    return ListenableBuilder(
      listenable: StoreCtl.i,
      builder: (context, _) {
        final p = context.p;
        final s = StoreCtl.i;
        final all = s.downloads.values.toList()..sort((a, b) => b.at.compareTo(a.at));
        final active = all.where((d) => d.active).toList();
        final failed = all.where((d) => d.state == DState.failed || d.state == DState.cancelled).toList();
        final doneNow = all.where((d) => d.state == DState.done).toList();
        final empty = active.isEmpty && failed.isEmpty && doneNow.isEmpty && log.isEmpty;
        return CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            LargeTitleHeader(
              title: t('downloadsTab'),
              trailing: failed.isEmpty && doneNow.isEmpty
                  ? null
                  : CapsuleButton(label: t('clear'), primary: false, width: 76, onTap: s.clearHistory),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(sidePad(w), 6, sidePad(w), 120),
              sliver: SliverList.list(children: [
                if (empty)
                  Padding(
                    padding: const EdgeInsets.only(top: 80),
                    child: Column(children: [
                      Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(color: p.tonal, shape: BoxShape.circle),
                        child: Icon(Icons.download_done_rounded, size: 40, color: p.text3),
                      ),
                      const SizedBox(height: 16),
                      Text(t('noDownloads'), style: T.title),
                      const SizedBox(height: 4),
                      Text(t('noDownloadsSub'), style: T.sub.copyWith(color: p.text2)),
                    ]),
                  ),
                if (active.isNotEmpty) ...[
                  SectionHeader(t('inProgress')),
                  Group(indent: 76, children: [for (final d in active) _ActiveTile(d: d)]),
                ],
                if (failed.isNotEmpty) ...[
                  SectionHeader(t('failedSec')),
                  Group(indent: 76, children: [for (final d in failed) _FailedTile(d: d)]),
                ],
                if (doneNow.isNotEmpty || log.isNotEmpty) ...[
                  SectionHeader(t('completed')),
                  Group(indent: 76, children: [
                    for (final d in doneNow)
                      _DoneTile(name: d.name, version: d.version, auto: !d.manual, at: d.at, pkg: d.pkg),
                    for (final e in log.take(12).where((e) => !doneNow.any((d) => d.name == e['name'] && d.version == e['version'])))
                      _DoneTile(
                        name: '${e['name']}',
                        version: '${e['version'] ?? ''}',
                        auto: e['auto'] == true,
                        at: DateTime.fromMillisecondsSinceEpoch((e['time'] ?? 0) as int),
                      ),
                  ]),
                ],
              ]),
            ),
          ],
        );
      },
    );
  }
}

Widget _icon(String pkg, double size) {
  final a = StoreCtl.i.byPkg(pkg);
  if (a == null) return SizedBox(width: size, height: size);
  return AppIcon(app: a, size: size, hero: false, shadow: false);
}

class _ActiveTile extends StatelessWidget {
  final Download d;
  const _ActiveTile({required this.d});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final a = StoreCtl.i.byPkg(d.pkg);
    final total = a?.size ?? 0;
    String label;
    switch (d.state) {
      case DState.downloading:
        final pct = d.progress ?? 0;
        label = total > 0
            ? '${t('downloading')} · ${t('ofSize', {
                'a': '${(total * pct / 100 / 1048576).toStringAsFixed(1)} MB',
                'b': '${(total / 1048576).toStringAsFixed(1)} MB'
              })}'
            : '${t('downloading')} · $pct%';
      case DState.installing:
        label = t('installing');
      case DState.waiting:
        label = t('waiting');
      default:
        label = d.error ?? t('queued'); // مثلاً: مستني النت
    }
    final determinate = d.state == DState.downloading && (d.progress ?? 0) > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
      child: Row(children: [
        _icon(d.pkg, 46),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.name, style: T.headline),
            const SizedBox(height: 2),
            Text(label, style: T.caption.copyWith(color: p.text2, fontWeight: FontWeight.w400)),
            const SizedBox(height: 7),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                height: 5,
                child: determinate
                    ? TweenAnimationBuilder<double>(
                        tween: Tween(end: (d.progress ?? 0) / 100),
                        duration: const Duration(milliseconds: 300),
                        builder: (_, v, __) =>
                            LinearProgressIndicator(value: v, backgroundColor: p.tonal, color: p.accent),
                      )
                    : (d.state == DState.queued
                        ? Container(color: p.tonal)
                        : LinearProgressIndicator(backgroundColor: p.tonal, color: p.accent)),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        _RoundAction(icon: Icons.close_rounded, onTap: () => StoreCtl.i.cancel(d.pkg)),
      ]),
    );
  }
}

class _FailedTile extends StatelessWidget {
  final Download d;
  const _FailedTile({required this.d});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final cancelled = d.state == DState.cancelled;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
      child: Row(children: [
        _icon(d.pkg, 46),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.name, style: T.headline),
            const SizedBox(height: 2),
            Row(children: [
              Icon(cancelled ? Icons.block_rounded : Icons.error_outline_rounded,
                  size: 14, color: cancelled ? p.text3 : p.danger),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  cancelled ? t('cancelledLabel') : (d.error ?? t('failed')),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: T.caption.copyWith(color: cancelled ? p.text3 : p.danger, fontWeight: FontWeight.w500),
                ),
              ),
            ]),
            Text(ago(d.at), style: T.caption.copyWith(color: p.text3, fontWeight: FontWeight.w400)),
          ]),
        ),
        const SizedBox(width: 10),
        CapsuleButton(label: t('retry'), primary: false, width: 92, onTap: () => StoreCtl.i.retry(d.pkg)),
      ]),
    );
  }
}

class _DoneTile extends StatelessWidget {
  final String name, version;
  final bool auto;
  final DateTime at;
  final String? pkg;
  const _DoneTile({required this.name, required this.version, required this.auto, required this.at, this.pkg});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final app = pkg != null ? StoreCtl.i.byPkg(pkg!) : StoreCtl.i.apps.where((a) => a.name == name).firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(children: [
        app == null ? const SizedBox(width: 46, height: 46) : AppIcon(app: app, size: 46, hero: false, shadow: false),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$name  $version', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.headline.copyWith(fontSize: 14)),
            Text('${auto ? t('automatic') : t('manual')} · ${ago(at)}',
                style: T.caption.copyWith(color: p.text2, fontWeight: FontWeight.w400)),
          ]),
        ),
        Icon(Icons.check_circle_rounded, color: p.accent, size: 22),
      ]),
    );
  }
}

class _RoundAction extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _RoundAction({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Pressable(
      onTap: onTap,
      radius: 18,
      focusScale: 1.12,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: p.tonal, shape: BoxShape.circle),
        child: Icon(icon, size: 19, color: p.text2),
      ),
    );
  }
}
