import 'package:flutter/material.dart';

import 'app_row.dart';
import 'discover.dart';
import 'l10n.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

/// مكتبتي: بحث + فلترة (الكل / المثبّتة / المتاحة / فيها تحديث) + حالة التحديث التلقائي
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final search = TextEditingController();
  final focus = FocusNode();
  Filter filter = Filter.all;

  @override
  void initState() {
    super.initState();
    searchRequest.addListener(_focusSearch);
    if (searchRequest.value > 0) WidgetsBinding.instance.addPostFrameCallback((_) => _focusSearch());
    search.addListener(() => setState(() {}));
  }

  void _focusSearch() {
    if (mounted) focus.requestFocus();
  }

  @override
  void dispose() {
    searchRequest.removeListener(_focusSearch);
    search.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return ListenableBuilder(
      listenable: StoreCtl.i,
      builder: (context, _) {
        final p = context.p;
        final s = StoreCtl.i;
        final q = search.text.trim();
        final list = s.filtered(filter, q);
        int count(Filter f) => s.filtered(f, q).length;
        return RefreshIndicator(
          color: p.accent,
          edgeOffset: MediaQuery.paddingOf(context).top + 100,
          onRefresh: () => s.load(refresh: true),
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              LargeTitleHeader(title: t('library')),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(sidePad(w), 6, sidePad(w), 120),
                sliver: SliverList.list(children: [
                  // البحث
                  Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: p.tonal, borderRadius: BorderRadius.circular(14)),
                    child: Row(children: [
                      Icon(Icons.search_rounded, color: p.text3, size: 21),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: search,
                          focusNode: focus,
                          textInputAction: TextInputAction.search,
                          style: T.body.copyWith(color: p.text),
                          cursorColor: p.accent,
                          decoration: InputDecoration(
                            isCollapsed: true,
                            border: InputBorder.none,
                            hintText: t('searchApps'),
                            hintStyle: T.body.copyWith(color: p.text3),
                          ),
                        ),
                      ),
                      if (q.isNotEmpty)
                        GestureDetector(
                          onTap: search.clear,
                          child: Icon(Icons.cancel_rounded, color: p.text3, size: 19),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  // الفلاتر
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    child: Row(children: [
                      for (final f in Filter.values) ...[
                        _FilterChip(
                          label: t(switch (f) {
                            Filter.all => 'filterAll',
                            Filter.installed => 'filterInstalled',
                            Filter.available => 'filterAvailable',
                            Filter.updates => 'filterUpdates',
                          }),
                          count: count(f),
                          selected: filter == f,
                          highlight: f == Filter.updates && count(f) > 0,
                          onTap: () => setState(() => filter = f),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ]),
                  ),
                  if (s.staleError != null && s.apps.isNotEmpty) ...[const SizedBox(height: 14), const StaleBanner()],
                  const SizedBox(height: 14),
                  const _AutoCard(),
                  if (filter == Filter.updates && list.length > 1) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: CapsuleButton(
                        label: t('updateAll'),
                        color: p.gold,
                        width: 112,
                        busy: s.updatingAll ? const Busy('') : null,
                        onTap: s.updateAll,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  AnimatedSwitcher(
                    duration: Duration(milliseconds: context.reduceMotion ? 0 : 220),
                    child: list.isEmpty
                        ? Padding(
                            key: const ValueKey('empty'),
                            padding: const EdgeInsets.symmetric(vertical: 46),
                            child: Column(children: [
                              Icon(Icons.search_off_rounded, size: 46, color: p.text3),
                              const SizedBox(height: 10),
                              Text(t('noResults'), style: T.headline),
                              Text(t('noResultsSub'), style: T.sub.copyWith(color: p.text2)),
                            ]),
                          )
                        : Group(
                            key: ValueKey('${filter.name}|$q'),
                            indent: 88,
                            children: [for (final a in list) AppRow(app: a, showNotes: filter == Filter.updates)],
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

class _FilterChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected, highlight;
  final VoidCallback onTap;
  const _FilterChip({required this.label, required this.count, required this.selected, required this.onTap, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Pressable(
      onTap: onTap,
      radius: 18,
      focusScale: 1.06,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? p.text : p.tonal,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(label,
              style: T.sub.copyWith(fontWeight: FontWeight.w600, color: selected ? p.bg : p.text2, height: 1.2)),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: highlight && !selected ? p.gold : (selected ? p.bg.withValues(alpha: 0.2) : p.line),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text('$count',
                style: T.caption.copyWith(
                    fontWeight: FontWeight.w800, color: highlight && !selected ? Colors.white : (selected ? p.bg : p.text2))),
          ),
        ]),
      ),
    );
  }
}

/// كارت صغير: التحديث التلقائي
class _AutoCard extends StatelessWidget {
  const _AutoCard();

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final s = StoreCtl.i;
    final on = s.settings['auto'] == true;
    final c = on ? p.accent : p.text3;
    final sub = [
      on ? t('autoEvery', {'h': s.settings['interval'] ?? 1}) : t('autoDisabled'),
    ].join();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withValues(alpha: 0.25)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.withValues(alpha: 0.14), shape: BoxShape.circle),
            child: _SyncIcon(spinning: s.loading, color: c, on: on),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(on ? t('autoOnShort') : t('autoOffShort'), style: T.headline),
              Text(sub, style: T.caption.copyWith(color: p.text2, fontWeight: FontWeight.w400)),
            ]),
          ),
          Pressable(
            onTap: () => s.setSetting('auto', !on),
            radius: 20,
            child: IgnorePointer(child: ExcludeFocus(child: Switch(value: on, onChanged: (_) {}))),
          ),
        ]),
        if (on && s.batteryRisk) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
            decoration: BoxDecoration(color: p.gold.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              Icon(Icons.battery_alert_rounded, size: 17, color: p.gold),
              const SizedBox(width: 8),
              Expanded(child: Text(t('batteryRisk'), style: T.caption.copyWith(color: p.text))),
              CapsuleButton(label: t('batteryFix'), color: p.gold, width: 76, height: 30, onTap: s.requestBattery),
            ]),
          ),
        ],
        const SizedBox(height: 10),
        Row(children: [
          Icon(s.silent ? Icons.bolt_rounded : Icons.touch_app_outlined, size: 15, color: p.text3),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              '${s.silent ? t('silentNote') : t('tapNote')}\n'
              '${s.lastChecked == null ? t('never') : t('lastCheck', {'t': ago(s.lastChecked!)})}',
              style: T.caption.copyWith(color: p.text2, fontWeight: FontWeight.w400),
            ),
          ),
          CapsuleButton(
            label: t('checkNow'),
            primary: false,
            width: 112,
            busy: s.loading ? const Busy('') : null,
            onTap: s.checkNow,
          ),
        ]),
      ]),
    );
  }
}

/// أيقونة المزامنة: بتلف بس وهو بيشيك فعلًا (ومش بتلف خالص لو الحركة مقللة)
class _SyncIcon extends StatefulWidget {
  final bool spinning, on;
  final Color color;
  const _SyncIcon({required this.spinning, required this.color, required this.on});
  @override
  State<_SyncIcon> createState() => _SyncIconState();
}

class _SyncIconState extends State<_SyncIcon> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_SyncIcon old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final go = widget.spinning && !context.reduceMotion;
    if (go && !c.isAnimating) c.repeat();
    if (!go && c.isAnimating) {
      c.stop();
      c.value = 0;
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
        turns: c,
        child: Icon(widget.on ? Icons.autorenew_rounded : Icons.pause_rounded, color: widget.color, size: 22),
      );
}
