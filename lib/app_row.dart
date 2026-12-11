import 'package:flutter/material.dart';

import 'details.dart';
import 'l10n.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

/// الزرار المناسب لكل تطبيق: تثبيت / تحديث / فتح
class AppAction {
  final String label;
  final bool primary;
  final VoidCallback? onTap;
  final bool isUpdate;
  const AppAction(this.label, this.primary, this.onTap, {this.isUpdate = false});

  static AppAction of(AppItem a) {
    final s = StoreCtl.i;
    if (a.apkUrl == null) return AppAction(t('soon'), false, null);
    if (!a.installed) return AppAction(t('install'), true, () => s.install(a));
    if (a.hasUpdate) return AppAction(t('update'), true, () => s.install(a), isUpdate: true);
    if (a.isSelf) return AppAction(t('upToDate'), false, null);
    return AppAction(t('open'), false, () => s.open(a));
  }
}

void openDetails(BuildContext context, AppItem a) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailsPage(app: a)));

/// سطر تطبيق في قايمة (زي App Store / Google Play)
class AppRow extends StatelessWidget {
  final AppItem app;
  final bool showNotes;
  const AppRow({super.key, required this.app, this.showNotes = false});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final act = AppAction.of(app);
    final busy = StoreCtl.i.busyOf(app.pkg);

    final meta = <String>[
      if (app.hasUpdate)
        (app.installedName == app.versionName
            ? '${app.versionName}  ·  build ${app.installedCode} → ${app.versionCode}'
            : '${app.installedName} → ${app.versionName}')
      else if (app.installed) t('installedV', {'v': app.installedName ?? ''})
      else if (app.versionName.isNotEmpty) app.versionName,
      if (app.sizeText.isNotEmpty && !app.installed || app.hasUpdate) app.sizeText,
      if (app.downloadCount > 0) '↓ ${app.downloadsText}',
    ].where((e) => e.isNotEmpty).join('  ·  ');

    return Pressable(
      onTap: () => openDetails(context, app),
      radius: 0,
      focusScale: 1.0,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Row(
          children: [
            AppIcon(app: app, size: 58),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(app.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.headline),
                  const SizedBox(height: 1),
                  Text(
                    showNotes && app.notes.isNotEmpty ? app.notes.split('\n').first : app.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.sub.copyWith(color: p.text2),
                  ),
                  const SizedBox(height: 4),
                  if (busy != null)
                    Text(
                      busy.progress != null && busy.progress! > 0 ? '${busy.label} · ${busy.progress}%' : busy.label,
                      style: T.caption.copyWith(color: p.accent, fontWeight: FontWeight.w700),
                    )
                  else
                  Row(children: [
                    if (app.installed && app.managed && !app.isSelf) ...[
                      Icon(Icons.autorenew_rounded, size: 13, color: p.accent),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.ltr,
                        style: T.caption.copyWith(color: app.hasUpdate ? p.gold : p.text3),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
            const SizedBox(width: 10),
            CapsuleButton(
              label: act.label,
              primary: act.primary,
              color: act.isUpdate ? p.gold : null,
              busy: busy,
              onTap: act.onTap,
              onCancel: () => StoreCtl.i.cancel(app.pkg),
            ),
          ],
        ),
      ),
    );
  }
}
