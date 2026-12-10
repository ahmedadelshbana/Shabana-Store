import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'l10n.dart';
import 'store.dart';
import 'ui.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  List<Map<String, dynamic>> log = [];

  @override
  void initState() {
    super.initState();
    _loadLog();
  }

  Future<void> _loadLog() async {
    final l = await StoreCtl.i.log();
    if (mounted) setState(() => log = l);
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final pad = w > 900 ? (w - 760) / 2 : (w > 600 ? 32.0 : 18.0);
    return Scaffold(
      body: AnimatedBg(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: StoreCtl.i,
            builder: (context, _) {
              final s = StoreCtl.i;
              final st = s.settings;
              var i = 0;
              Widget anim(Widget w) => w.animate(delay: (60 * i++).ms).fadeIn(duration: 350.ms).slideY(begin: 0.12);
              return ListView(
                padding: EdgeInsets.fromLTRB(pad, 10, pad, 40),
                children: [
                  Row(
                    children: [
                      RoundBtn(
                        icon: isEn ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 14),
                      Text(t('settings'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                    ],
                  ),

                  // ---------- التحديثات ----------
                  SectionTitle(t('updatesSection')),
                  anim(_SwitchRow(
                    icon: Icons.autorenew_rounded,
                    title: t('autoUpdate'),
                    sub: t('autoUpdateSub'),
                    value: st['auto'] == true,
                    autofocus: true,
                    onChanged: (v) => s.setSetting('auto', v),
                  )),
                  const SizedBox(height: 10),
                  anim(_SwitchRow(
                    icon: Icons.wifi_rounded,
                    title: t('wifiOnly'),
                    sub: t('wifiOnlySub'),
                    value: st['wifiOnly'] == true,
                    onChanged: (v) => s.setSetting('wifiOnly', v),
                  )),
                  const SizedBox(height: 10),
                  anim(Glass(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.timer_outlined, color: C.accent),
                          const SizedBox(width: 12),
                          Text(t('checkEvery'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        ]),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            for (final h in const [1, 3, 6, 12]) ...[
                              Expanded(
                                child: _Choice(
                                  label: t('hours', {'h': h}),
                                  selected: st['interval'] == h,
                                  onTap: () => s.setSetting('interval', h),
                                ),
                              ),
                              if (h != 12) const SizedBox(width: 8),
                            ],
                          ],
                        ),
                      ],
                    ),
                  )),
                  const SizedBox(height: 12),
                  anim(SizedBox(
                    width: double.infinity,
                    child: ActionBtn(
                      label: t('checkNow'),
                      icon: Icons.cloud_sync_rounded,
                      color: C.accent,
                      busy: s.loading ? Busy(t('checking')) : null,
                      onTap: () async {
                        await s.checkNow();
                        _loadLog();
                      },
                    ),
                  )),

                  // ---------- اللغة ----------
                  SectionTitle(t('language')),
                  anim(Row(
                    children: [
                      Expanded(
                        child: _Choice(
                          label: 'العربية',
                          selected: st['lang'] != 'en',
                          big: true,
                          onTap: () => s.setSetting('lang', 'ar'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _Choice(
                          label: 'English',
                          selected: st['lang'] == 'en',
                          big: true,
                          onTap: () => s.setSetting('lang', 'en'),
                        ),
                      ),
                    ],
                  )),

                  // ---------- آخر التحديثات ----------
                  SectionTitle(t('recent')),
                  anim(Glass(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    child: log.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text(t('noRecent'), style: const TextStyle(color: C.muted)),
                          )
                        : Column(
                            children: [
                              for (final e in log.take(10))
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 9),
                                  child: Row(
                                    children: [
                                      Icon(e['auto'] == true ? Icons.autorenew_rounded : Icons.touch_app_outlined,
                                          size: 18, color: e['auto'] == true ? C.accent : C.muted),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text('${e['name']}  ${e['version'] ?? ''}',
                                            style: const TextStyle(fontWeight: FontWeight.w700)),
                                      ),
                                      Text(
                                        '${e['auto'] == true ? t('auto') : t('manual')} • '
                                        '${ago(DateTime.fromMillisecondsSinceEpoch((e['time'] ?? 0) as int))}',
                                        style: const TextStyle(color: C.muted, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                  )),

                  // ---------- عن المتجر ----------
                  SectionTitle(t('aboutStore')),
                  anim(Glass(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.asset('assets/logo.png', width: 54, height: 54),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Shabana Store', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                                  Text('${t('version')} ${s.info['version'] ?? ''} (build ${s.info['build'] ?? ''})',
                                      textDirection: TextDirection.ltr,
                                      style: const TextStyle(color: C.muted, fontSize: 12.5)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 26, color: C.border),
                        _InfoRow(Icons.devices_rounded, t('device'),
                            '${s.info['device'] ?? ''} • Android ${s.info['release'] ?? ''}'),
                        _InfoRow(
                          s.silent ? Icons.bolt_rounded : Icons.touch_app_outlined,
                          t('autoUpdate'),
                          s.silent ? t('silentYes') : t('silentNo'),
                          color: s.silent ? C.accent : C.gold,
                        ),
                        if (s.lastChecked != null)
                          _InfoRow(Icons.schedule_rounded, t('updated'), t('lastCheck', {'t': ago(s.lastChecked!)})),
                        const SizedBox(height: 8),
                        Text(t('madeBy'), style: const TextStyle(color: C.muted, fontSize: 12)),
                      ],
                    ),
                  )),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final bool value, autofocus;
  final ValueChanged<bool> onChanged;
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.sub,
    required this.value,
    required this.onChanged,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) => Pressable(
        autofocus: autofocus,
        onTap: () => onChanged(!value),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        focusScale: 1.02,
        child: Row(
          children: [
            AnimatedContainer(
              duration: 250.ms,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (value ? C.accent : C.muted).withValues(alpha: 0.16),
              ),
              child: Icon(icon, color: value ? C.accent : C.muted),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text(sub, style: const TextStyle(color: C.muted, fontSize: 12.5)),
                ],
              ),
            ),
            ExcludeFocus(
              child: IgnorePointer(child: Switch(value: value, onChanged: (_) {})),
            ),
          ],
        ),
      );
}

class _Choice extends StatelessWidget {
  final String label;
  final bool selected, big;
  final VoidCallback onTap;
  const _Choice({required this.label, required this.selected, required this.onTap, this.big = false});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        radius: 14,
        focusScale: 1.06,
        color: selected ? C.accent.withValues(alpha: 0.22) : null,
        borderColor: selected ? C.accent : null,
        child: SizedBox(
          height: big ? 54 : 44,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: big ? 16 : 14,
                color: selected ? C.accent : Colors.white70,
              ),
            ),
          ),
        ),
      );
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final Color color;
  const _InfoRow(this.icon, this.label, this.value, {this.color = C.muted});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Text(label, style: const TextStyle(color: C.muted, fontSize: 13)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}
