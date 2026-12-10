import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_row.dart';
import 'discover.dart';
import 'l10n.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

/// صفحة تصنيف: راس ملوّن بلون التصنيف + تطبيقاته
class CategoryPage extends StatelessWidget {
  final Category category;
  const CategoryPage({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final top = MediaQuery.paddingOf(context).top;
    final c = category.color;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Theme.of(context).brightness == Brightness.dark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
      body: ListenableBuilder(
        listenable: StoreCtl.i,
        builder: (context, _) {
          final p = context.p;
          final apps = StoreCtl.i.inCategory(category.id);
          final others = StoreCtl.i.categories.where((x) => x.id != category.id).toList();
          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Container(
                  padding: EdgeInsets.fromLTRB(sidePad(w) + 4, top + 8, sidePad(w) + 4, 26),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [c, Color.lerp(c, Colors.black, 0.45)!],
                    ),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Theme(
                      data: Theme.of(context).copyWith(brightness: Brightness.dark),
                      child: Builder(
                        builder: (context) => IconBtn(
                          icon: Directionality.of(context) == TextDirection.rtl
                              ? Icons.arrow_forward_ios_rounded
                              : Icons.arrow_back_ios_new_rounded,
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Hero(
                      tag: 'cat-${category.id}',
                      child: Icon(catIcon(category.icon), size: 44, color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    Text(category.name, style: T.largeTitle.copyWith(color: Colors.white)),
                    const SizedBox(height: 2),
                    Text(
                      apps.isEmpty ? t('comingSoon') : (apps.length == 1 ? t('oneApp') : t('appsCount', {'n': apps.length})),
                      style: T.sub.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                    ),
                  ]),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(sidePad(w), 16, sidePad(w), 60),
                sliver: SliverList.list(children: [
                  if (apps.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Column(children: [
                        Icon(catIcon(category.icon), size: 46, color: p.text3),
                        const SizedBox(height: 10),
                        Text(t('categoryEmpty'), style: T.sub.copyWith(color: p.text2)),
                      ]),
                    )
                  else
                    Reveal(child: Group(indent: 88, children: [for (final a in apps) AppRow(app: a)])),
                  if (others.isNotEmpty) ...[
                    SectionHeader(t('moreCategories')),
                    CategoryGrid(categories: others),
                  ],
                ]),
              ),
            ],
          );
        },
      ),
    ),
    );
  }
}
