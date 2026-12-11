import 'package:flutter/material.dart';

import 'app_row.dart';
import 'category.dart';
import 'discover.dart';
import 'l10n.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

class DetailsPage extends StatefulWidget {
  final AppItem app;
  const DetailsPage({super.key, required this.app});
  @override
  State<DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<DetailsPage> {
  List<Release>? releases;
  final scroll = ScrollController();
  double scrolled = 0;

  @override
  void initState() {
    super.initState();
    scroll.addListener(() {
      final v = (scroll.offset / 120).clamp(0.0, 1.0);
      if ((v - scrolled).abs() > 0.02) setState(() => scrolled = v);
    });
    StoreCtl.i.history(widget.app).then((r) {
      if (mounted) setState(() => releases = r);
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final p = context.p;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: ListenableBuilder(
        listenable: StoreCtl.i,
        builder: (context, _) {
          final app = StoreCtl.i.apps.firstWhere((a) => a.id == widget.app.id, orElse: () => widget.app);
          final act = AppAction.of(app);
          final busy = StoreCtl.i.busyOf(app.pkg);
          return Stack(
            children: [
              // خلفية بلون التطبيق بتختفي مع السكرول
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 300 + top,
                child: Opacity(
                  opacity: 1 - scrolled,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [app.color.withValues(alpha: p.dark ? 0.28 : 0.2), p.bg.withValues(alpha: 0)],
                      ),
                    ),
                  ),
                ),
              ),
              ListView(
                controller: scroll,
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(sidePad(w) + 4, top + 64, sidePad(w) + 4, 60),
                children: [
                  // ----- الراس: أيقونة + اسم + زرار -----
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppIcon(app: app, size: w > 640 ? 128 : 112),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(app.name, style: T.title.copyWith(fontSize: 22)),
                            const SizedBox(height: 2),
                            Text(app.tagline,
                                maxLines: 2, overflow: TextOverflow.ellipsis, style: T.sub.copyWith(color: p.text2)),
                            const SizedBox(height: 14),
                            Row(children: [
                              CapsuleButton(
                                label: act.label,
                                primary: act.primary,
                                color: act.isUpdate ? p.gold : null,
                                busy: busy,
                                onCancel: () => StoreCtl.i.cancel(app.pkg),
                                autofocus: true,
                                width: 96,
                                height: 34,
                                onTap: act.onTap,
                              ),
                              if (busy != null) ...[
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    busy.progress != null && busy.progress! > 0
                                        ? '${busy.label} · ${busy.progress}%'
                                        : busy.label,
                                    style: T.sub.copyWith(color: p.accent, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ] else
                                const Spacer(),
                              if (app.installed && !app.isSelf && busy == null)
                                IconBtn(icon: Icons.delete_outline_rounded, onTap: () => StoreCtl.i.uninstall(app)),
                            ]),
                          ],
                        ),
                      ),
                    ],
                  ),
                  // الأجهزة المدعومة + التصنيف
                  const SizedBox(height: 14),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    if (app.platforms.contains('phone'))
                      _Chip(icon: Icons.smartphone_rounded, label: t('phone')),
                    if (app.platforms.contains('tv'))
                      _Chip(icon: Icons.tv_rounded, label: t('androidTv')),
                    if (StoreCtl.i.categoryOf(app.category) case final cat?)
                      _Chip(
                        icon: catIcon(cat.icon),
                        label: cat.name,
                        color: cat.color,
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => CategoryPage(category: cat))),
                      ),
                  ]),
                  if (app.hasUpdate && busy == null) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () => StoreCtl.i.open(app),
                        icon: Icon(Icons.open_in_new_rounded, size: 16, color: p.accent),
                        label: Text(t('open'), style: T.sub.copyWith(color: p.accent, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                  if (app.installed && !app.managed && !app.isSelf && StoreCtl.i.silent) ...[
                    const SizedBox(height: 10),
                    Text(t('outsideInstall'), style: T.caption.copyWith(color: p.text2, fontWeight: FontWeight.w400)),
                  ],

                  // ----- شريط المعلومات (زي App Store) -----
                  const SizedBox(height: 22),
                  Reveal(child: _InfoStrip(app: app)),

                  // ----- الجديد -----
                  Reveal(index: 1, child: SectionHeader(t('whatsNew'))),
                  Reveal(
                    index: 2,
                    child: Group(padding: const EdgeInsets.all(16), dividers: false, children: [
                      Row(children: [
                        Text(app.versionName.isEmpty ? '—' : app.versionName,
                            textDirection: TextDirection.ltr, style: T.headline.copyWith(color: p.accent)),
                        const Spacer(),
                        if (app.date != null) Text(ago(app.date!), style: T.caption.copyWith(color: p.text3)),
                      ]),
                      const SizedBox(height: 8),
                      Text(_clean(app.notes), style: T.body.copyWith(color: p.text)),
                    ]),
                  ),

                  // ----- عن التطبيق -----
                  Reveal(index: 3, child: SectionHeader(t('about'))),
                  Reveal(
                    index: 4,
                    child: Text(app.description, style: T.body.copyWith(color: p.text2, fontSize: 14.5)),
                  ),

                  // ----- سجل النسخ -----
                  if ((releases ?? []).length > 1) ...[
                    Reveal(index: 5, child: SectionHeader(t('history'))),
                    Reveal(
                      index: 6,
                      child: Group(indent: 16, children: [
                        for (final r in releases!.skip(1))
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Text(r.version.isEmpty ? '#${r.code}' : r.version,
                                    textDirection: TextDirection.ltr, style: T.headline.copyWith(fontSize: 14)),
                                const SizedBox(width: 8),
                                Text('build ${r.code}', style: T.caption.copyWith(color: p.text3)),
                                const Spacer(),
                                if (r.date != null) Text(ago(r.date!), style: T.caption.copyWith(color: p.text3)),
                              ]),
                              const SizedBox(height: 4),
                              Text(_clean(r.notes), style: T.sub.copyWith(color: p.text2)),
                            ]),
                          ),
                      ]),
                    ),
                  ],
                ],
              ),
              // ----- الشريط اللي فوق -----
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: EdgeInsetsDirectional.only(top: top + 8, start: 10, end: 14, bottom: 8),
                  decoration: BoxDecoration(
                    color: p.bg.withValues(alpha: scrolled * 0.94),
                    border: Border(bottom: BorderSide(color: p.line.withValues(alpha: scrolled), width: 0.6)),
                  ),
                  child: Row(children: [
                    IconBtn(
                      icon: Directionality.of(context) == TextDirection.rtl
                          ? Icons.arrow_forward_ios_rounded
                          : Icons.arrow_back_ios_new_rounded,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Opacity(
                        opacity: scrolled,
                        child: Row(children: [
                          AppIcon(app: app, size: 30, hero: false, shadow: false),
                          const SizedBox(width: 10),
                          Expanded(child: Text(app.name, style: T.headline, overflow: TextOverflow.ellipsis)),
                        ]),
                      ),
                    ),
                    AnimatedOpacity(
                      opacity: scrolled > 0.9 ? 1 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: IgnorePointer(
                        ignoring: scrolled < 0.9,
                        child: ExcludeFocus(
                          excluding: scrolled < 0.9,
                          child: CapsuleButton(
                            label: act.label,
                            primary: act.primary,
                            color: act.isUpdate ? p.gold : null,
                            busy: busy,
                            width: 78,
                            height: 30,
                            onTap: act.onTap,
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _clean(String notes) {
    final lines = notes
        .split('\n')
        .where((l) => l.trim().isNotEmpty && !l.startsWith('Co-Authored') && !l.startsWith('Claude-Session'))
        .toList();
    return lines.isEmpty ? t('noNotes') : lines.join('\n');
  }
}

class _InfoStrip extends StatelessWidget {
  final AppItem app;
  const _InfoStrip({required this.app});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final cells = <(String, String, IconData)>[
      (t('version'), app.versionName.isEmpty ? '—' : app.versionName, Icons.tag_rounded),
      (t('size'), app.sizeText.isEmpty ? '—' : app.sizeText, Icons.sd_storage_outlined),
      (t('updated'), app.date == null ? '—' : ago(app.date!), Icons.schedule_rounded),
      (t('downloadsCol'), app.downloadsText, Icons.download_rounded),
      (t('autoCol'), app.managed || !app.installed ? t('autoYes') : t('autoNo'), Icons.autorenew_rounded),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: Border.symmetric(horizontal: BorderSide(color: p.line, width: 0.6)),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (var i = 0; i < cells.length; i++) ...[
              if (i > 0) VerticalDivider(width: 1, thickness: 0.6, color: p.line),
              Expanded(
                child: Column(children: [
                  Text(cells[i].$1, maxLines: 1, style: T.eyebrow.copyWith(color: p.text3, fontSize: 9.5)),
                  const SizedBox(height: 6),
                  Icon(cells[i].$3, size: 18, color: p.text2),
                  const SizedBox(height: 4),
                  Text(cells[i].$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      style: T.sub.copyWith(fontWeight: FontWeight.w700, color: p.text)),
                ]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final VoidCallback? onTap;
  const _Chip({required this.icon, required this.label, this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final c = color ?? p.text2;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color == null ? p.tonal : c.withValues(alpha: p.dark ? 0.2 : 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: c),
        const SizedBox(width: 5),
        Text(label, style: T.caption.copyWith(color: color == null ? p.text2 : c, fontWeight: FontWeight.w600)),
        if (onTap != null) ...[const SizedBox(width: 2), Icon(Icons.chevron_right_rounded, size: 15, color: c)],
      ]),
    );
    return onTap == null ? chip : Pressable(onTap: onTap, radius: 16, child: chip);
  }
}
