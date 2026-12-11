import 'package:flutter/material.dart';

import 'discover.dart';
import 'l10n.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return ListenableBuilder(
      listenable: StoreCtl.i,
      builder: (context, _) {
        final p = context.p;
        final s = StoreCtl.i;
        final st = s.settings;
        return CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            LargeTitleHeader(title: t('settings')),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(sidePad(w), 4, sidePad(w), 120),
              sliver: SliverList.list(children: [
                // ---------- الشكل ----------
                Reveal(child: _Label(t('appearance'))),
                Reveal(
                  index: 1,
                  child: Group(padding: const EdgeInsets.all(14), children: [
                    Row(children: [
                      for (final m in const ['system', 'light', 'dark'])
                        Expanded(
                          child: _ThemeTile(
                            mode: m,
                            selected: (st['theme'] ?? 'system') == m,
                            onTap: () => s.setSetting('theme', m),
                          ),
                        ),
                    ]),
                  ]),
                ),

                // ---------- اللغة ----------
                Reveal(index: 2, child: _Label(t('language'))),
                Reveal(
                  index: 3,
                  child: Group(indent: 16, children: [
                    _RadioRow(label: 'English', selected: isEn, onTap: () => s.setSetting('lang', 'en')),
                    _RadioRow(label: 'العربية', selected: !isEn, onTap: () => s.setSetting('lang', 'ar')),
                  ]),
                ),

                // ---------- الحركة ----------
                Reveal(index: 4, child: _Label(t('motion'))),
                Reveal(
                  index: 4,
                  child: Group(indent: 16, children: [
                    _RadioRow(
                      label: t('motionSystem'),
                      selected: (st['motion'] ?? 'system') != 'reduced',
                      onTap: () => s.setSetting('motion', 'system'),
                    ),
                    _RadioRow(
                      label: t('motionReduced'),
                      selected: st['motion'] == 'reduced',
                      onTap: () => s.setSetting('motion', 'reduced'),
                    ),
                  ]),
                ),

                // ---------- التحديث التلقائي ----------
                Reveal(index: 4, child: _Label(t('autoUpdates'))),
                Reveal(
                  index: 5,
                  child: Group(indent: 62, children: [
                    _SwitchRow(
                      icon: Icons.autorenew_rounded,
                      title: t('autoUpdate'),
                      sub: t('autoUpdateSub'),
                      value: st['auto'] == true,
                      onChanged: (v) => s.setSetting('auto', v),
                    ),
                    _SwitchRow(
                      icon: Icons.wifi_rounded,
                      title: t('wifiOnly'),
                      sub: t('wifiOnlySub'),
                      value: st['wifiOnly'] == true,
                      onChanged: (v) => s.setSetting('wifiOnly', v),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            _IconBubble(Icons.timer_outlined, p.accent),
                            const SizedBox(width: 14),
                            Text(t('checkEvery'), style: T.headline),
                          ]),
                          const SizedBox(height: 12),
                          _Segmented(
                            items: [for (final h in const [1, 3, 6, 12]) t('hours', {'h': h})],
                            index: const [1, 3, 6, 12].indexOf((st['interval'] ?? 1) as int),
                            onChanged: (i) => s.setSetting('interval', const [1, 3, 6, 12][i]),
                          ),
                        ],
                      ),
                    ),
                  ]),
                ),

                // ---------- التحديث في الخلفية ----------
                Reveal(index: 6, child: _Label(t('background'))),
                Reveal(
                  index: 6,
                  child: Group(indent: 62, children: [
                    Pressable(
                      onTap: s.batteryRisk ? s.requestBattery : null,
                      radius: 0,
                      focusScale: 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                        child: Row(children: [
                          _IconBubble(s.batteryRisk ? Icons.battery_alert_rounded : Icons.battery_full_rounded,
                              s.batteryRisk ? p.gold : p.accent),
                          const SizedBox(width: 14),
                          Expanded(child: Text(s.batteryRisk ? t('batteryRisk') : t('batteryOk'), style: T.headline)),
                          if (s.batteryRisk)
                            CapsuleButton(label: t('batteryFix'), color: p.gold, width: 76, onTap: s.requestBattery),
                        ]),
                      ),
                    ),
                    if (s.aggressiveOem)
                      Pressable(
                        onTap: s.openAppSettings,
                        radius: 0,
                        focusScale: 1,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                          child: Row(children: [
                            _IconBubble(Icons.rocket_launch_rounded, p.accent),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(t('autostart'), style: T.headline),
                                Text(t('autostartSub'), style: T.caption.copyWith(color: p.text2, fontWeight: FontWeight.w400)),
                              ]),
                            ),
                            CapsuleButton(label: t('open2'), primary: false, width: 76, onTap: s.openAppSettings),
                          ]),
                        ),
                      ),
                  ]),
                ),

                // ---------- عن المتجر ----------
                Reveal(index: 6, child: _Label(t('aboutStore'))),
                Reveal(
                  index: 7,
                  child: Group(indent: 16, children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(13),
                          child: Image.asset('assets/logo.png', width: 52, height: 52),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Shabana Store', style: T.headline),
                            Text(t('madeBy'), style: T.caption.copyWith(color: p.text2)),
                          ]),
                        ),
                      ]),
                    ),
                    _InfoRow(t('storeVersion'), '${s.info['version'] ?? ''} (${s.info['build'] ?? ''})'),
                    _InfoRow(t('device'), '${s.info['device'] ?? ''} · Android ${s.info['release'] ?? ''}'),
                    _InfoRow(t('silentInstall'), s.silent ? t('supported') : t('needsTap'),
                        color: s.silent ? p.accent : p.gold),
                  ]),
                ),
              ]),
            ),
          ],
        );
      },
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(6, 24, 6, 8),
        child: Text(text, style: T.caption.copyWith(color: context.p.text2, fontSize: 12.5, fontWeight: FontWeight.w600)),
      );
}

class _IconBubble extends StatelessWidget {
  final IconData icon;
  final Color color;
  const _IconBubble(this.icon, this.color);
  @override
  Widget build(BuildContext context) => Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, size: 18, color: color),
      );
}

class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchRow({required this.icon, required this.title, required this.sub, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Pressable(
      onTap: () => onChanged(!value),
      radius: 0,
      focusScale: 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          _IconBubble(icon, value ? p.accent : p.text3),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: T.headline),
              Text(sub, style: T.caption.copyWith(color: p.text2, fontWeight: FontWeight.w400)),
            ]),
          ),
          IgnorePointer(child: ExcludeFocus(child: Switch(value: value, onChanged: (_) {}))),
        ]),
      ),
    );
  }
}

class _RadioRow extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _RadioRow({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Pressable(
      onTap: onTap,
      radius: 0,
      focusScale: 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(children: [
          Expanded(child: Text(label, style: T.headline.copyWith(fontWeight: FontWeight.w500))),
          AnimatedScale(
            scale: selected ? 1 : 0,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            child: Icon(Icons.check_rounded, color: p.accent, size: 22),
          ),
        ]),
      ),
    );
  }
}

/// اختيار الثيم: معاينة صغيرة لكل وضع (زي One UI)
class _ThemeTile extends StatelessWidget {
  final String mode;
  final bool selected;
  final VoidCallback onTap;
  const _ThemeTile({required this.mode, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    Widget half(P q) => Container(
          color: q.bg,
          padding: const EdgeInsets.all(6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(height: 6, width: 26, decoration: BoxDecoration(color: q.text, borderRadius: BorderRadius.circular(3))),
            const SizedBox(height: 6),
            Container(height: 16, decoration: BoxDecoration(color: q.surface, borderRadius: BorderRadius.circular(5))),
            const SizedBox(height: 4),
            Container(height: 16, decoration: BoxDecoration(color: q.surface, borderRadius: BorderRadius.circular(5))),
          ]),
        );
    final preview = switch (mode) {
      'light' => half(P.light),
      'dark' => half(P.darkP),
      _ => Row(children: [Expanded(child: half(P.light)), Expanded(child: half(P.darkP))]),
    };
    return Pressable(
      onTap: onTap,
      radius: 16,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Column(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            height: 82,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected ? p.accent : p.line, width: selected ? 2.2 : 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: preview,
          ),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? p.accent : Colors.transparent,
                border: Border.all(color: selected ? p.accent : p.text3, width: 1.6),
              ),
              child: selected ? Icon(Icons.check_rounded, size: 13, color: p.onAccent) : null,
            ),
            const SizedBox(width: 6),
            Text(t(mode), style: T.sub.copyWith(fontWeight: FontWeight.w600)),
          ]),
        ]),
      ),
    );
  }
}

/// أزرار مجمعة مع مؤشر بيتحرك
class _Segmented extends StatelessWidget {
  final List<String> items;
  final int index;
  final ValueChanged<int> onChanged;
  const _Segmented({required this.items, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final i = index < 0 ? 0 : index;
    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: p.tonal, borderRadius: BorderRadius.circular(12)),
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth / items.length;
        final dir = Directionality.of(context);
        return Stack(children: [
          AnimatedPositionedDirectional(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            start: w * i,
            top: 0,
            bottom: 0,
            width: w,
            child: Container(
              decoration: BoxDecoration(
                color: p.dark ? p.surface2 : p.surface,
                borderRadius: BorderRadius.circular(9),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 6, offset: const Offset(0, 2))],
              ),
            ),
          ),
          Row(
            textDirection: dir,
            children: [
              for (var k = 0; k < items.length; k++)
                Expanded(
                  child: Pressable(
                    onTap: () => onChanged(k),
                    radius: 9,
                    child: Center(
                      child: Text(
                        items[k],
                        style: T.sub.copyWith(
                          fontWeight: k == i ? FontWeight.w700 : FontWeight.w500,
                          color: k == i ? p.text : p.text2,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ]);
      }),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label, value;
  final Color? color;
  const _InfoRow(this.label, this.value, {this.color});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(children: [
        Text(label, style: T.sub.copyWith(color: p.text2)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.sub.copyWith(fontWeight: FontWeight.w600, color: color ?? p.text)),
        ),
      ]),
    );
  }
}
