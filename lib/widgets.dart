import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'l10n.dart';
import 'store.dart';
import 'theme.dart';

/// أي حاجة تتضغط: بتصغر لما تتداس، ولما الريموت يقف عليها بتكبر ويظهر حواليها إطار
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool autofocus;
  final double radius;
  final double focusScale;
  final ValueChanged<bool>? onFocus;

  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.autofocus = false,
    this.radius = 18,
    this.focusScale = 1.03,
    this.onFocus,
  });

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool focused = false, pressed = false;

  void _tap() {
    if (widget.onTap == null) return;
    HapticFeedback.selectionClick();
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return FocusableActionDetector(
      enabled: widget.onTap != null,
      autofocus: widget.autofocus,
      mouseCursor: widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      onFocusChange: (v) => widget.onFocus?.call(v),
      // الإطار والتكبير بيظهروا بس لما بتتنقّل بالريموت أو الكيبورد، مش باللمس
      onShowFocusHighlight: (v) {
        setState(() => focused = v);
        if (v) {
          Scrollable.ensureVisible(context,
              alignment: 0.5, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
        }
      },
      actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => _tap())},
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => setState(() => pressed = true),
        onTapUp: (_) => setState(() => pressed = false),
        onTapCancel: () => setState(() => pressed = false),
        onTap: widget.onTap == null ? null : _tap,
        child: AnimatedScale(
          scale: pressed ? 0.965 : (focused ? widget.focusScale : 1),
          duration: Duration(milliseconds: pressed ? 90 : 240),
          curve: pressed ? Curves.easeOut : Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius + 3),
              border: Border.all(color: focused ? p.accent : Colors.transparent, width: 2.5),
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// الزرار الكبسولة زي App Store: بيتحول لدايرة تقدّم وقت التنزيل
class CapsuleButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Busy? busy;
  final bool primary;
  final Color? color;
  final double width;
  final double height;
  final bool autofocus;
  final IconData? icon;
  /// لو موجود: الضغط على الدايرة وهي شغالة بيوقف التنزيل
  final VoidCallback? onCancel;

  const CapsuleButton({
    super.key,
    required this.label,
    this.onTap,
    this.onCancel,
    this.busy,
    this.primary = true,
    this.color,
    this.width = 82,
    this.height = 34,
    this.autofocus = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    // على التليفزيون الزرار أكبر
    final k = isTv.value ? 1.25 : 1.0;
    final width = this.width * k;
    final height = this.height * k;
    final c = color ?? p.accent;
    final isBusy = busy != null;
    final disabled = onTap == null && !isBusy;
    final bg = disabled ? p.tonal : (primary ? c : p.tonal);
    final fg = disabled
        ? p.text3
        : (primary ? (c == p.accent ? p.onAccent : (p.dark ? const Color(0xFF1C1405) : Colors.white)) : c);
    final ring = height + 4;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeInOutCubic,
      width: isBusy ? ring : width,
      height: isBusy ? ring : height,
      child: isBusy
          ? Semantics(
              button: onCancel != null,
              label: onCancel != null ? t('stop') : busy!.label,
              child: Pressable(
                onTap: onCancel,
                radius: ring / 2,
                focusScale: 1.1,
                child: _Ring(progress: busy!.progress, color: c, track: p.tonal, size: ring, stop: onCancel != null),
              ),
            )
          : Pressable(
              onTap: onTap,
              autofocus: autofocus,
              radius: height / 2,
              focusScale: 1.08,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(height / 2)),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[Icon(icon, size: height * 0.5, color: fg), const SizedBox(width: 6)],
                      Text(
                        label.toUpperCase(),
                        style: TextStyle(
                          color: fg,
                          fontWeight: FontWeight.w700,
                          fontSize: height > 40 ? 14.5 : 12.5,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _Ring extends StatefulWidget {
  final int? progress;
  final Color color, track;
  final double size;
  final bool stop;
  const _Ring({required this.progress, required this.color, required this.track, required this.size, this.stop = false});
  @override
  State<_Ring> createState() => _RingState();
}

class _RingState extends State<_Ring> with SingleTickerProviderStateMixin {
  late final AnimationController spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  bool get _indeterminate => widget.progress == null || widget.progress == 0;

  // بتلف بس وهي مش عارفة النسبة (مستنية أو بتسطّب)، ولما النسبة تظهر بتقف
  void _sync() {
    final go = _indeterminate && !context.reduceMotion;
    if (go && !spin.isAnimating) spin.repeat();
    if (!go && spin.isAnimating) spin.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Ring old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pct = widget.progress;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: (pct ?? 0) / 100),
      duration: const Duration(milliseconds: 300),
      builder: (_, v, __) => AnimatedBuilder(
        animation: spin,
        builder: (_, __) => CustomPaint(
          painter: _RingPainter(
            value: pct == null ? null : v,
            spin: spin.value,
            color: widget.color,
            track: widget.track,
          ),
          child: Center(
            child: widget.stop
                // مربع الإيقاف (زي App Store)
                ? Container(
                    width: widget.size * 0.28,
                    height: widget.size * 0.28,
                    decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(2.5)),
                  )
                : (pct == null || pct == 0
                    ? const SizedBox()
                    : Text('$pct',
                        style: TextStyle(fontSize: widget.size * 0.27, fontWeight: FontWeight.w700, color: widget.color))),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double? value;
  final double spin;
  final Color color, track;
  _RingPainter({required this.value, required this.spin, required this.color, required this.track});

  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromLTWH(2.5, 2.5, s.width - 5, s.height - 5);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..color = track;
    canvas.drawArc(r, 0, math.pi * 2, false, base);
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..color = color;
    if (value == null || value == 0) {
      canvas.drawArc(r, spin * math.pi * 2, math.pi * 0.6, false, fg);
    } else {
      canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value!.clamp(0.0, 1.0), false, fg);
    }
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.value != value || o.spin != spin || o.color != color;
}

/// أيقونة التطبيق (بشكل squircle) مع انتقال Hero
class AppIcon extends StatelessWidget {
  final AppItem app;
  final double size;
  final bool hero;
  final bool shadow;
  const AppIcon({super.key, required this.app, this.size = 60, this.hero = true, this.shadow = true});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final radius = size * 0.225;
    final img = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: p.line.withValues(alpha: p.dark ? 0.6 : 1), width: 0.6),
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: (p.dark ? Colors.black : app.color).withValues(alpha: p.dark ? 0.4 : 0.18),
                  blurRadius: size * 0.22,
                  offset: Offset(0, size * 0.06),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.network(
          app.icon,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => Container(
            color: app.color.withValues(alpha: 0.18),
            child: Icon(Icons.apps_rounded, color: app.color, size: size * 0.5),
          ),
        ),
      ),
    );
    return hero ? Hero(tag: 'icon-${app.id}', child: img) : img;
  }
}

/// مجموعة بحواف مدورة (زي One UI)
class Group extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsets padding;
  final bool dividers;
  final double indent;
  const Group({super.key, required this.children, this.padding = EdgeInsets.zero, this.dividers = true, this.indent = 16});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (dividers && i < children.length - 1) {
        items.add(Divider(height: 1, thickness: 0.6, color: p.line, indent: indent, endIndent: 16));
      }
    }
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: p.dark
            ? null
            : [BoxShadow(color: Colors.black.withValues(alpha: 0.035), blurRadius: 16, offset: const Offset(0, 4))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: items),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const SectionHeader(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 26, 4, 10),
        child: Row(
          children: [
            Expanded(child: Text(title, style: T.title)),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

class Tag extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Tag(this.text, {super.key, required this.color, this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: context.p.dark ? 0.18 : 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 3)],
          Text(text, style: T.caption.copyWith(color: color, fontWeight: FontWeight.w700)),
        ]),
      );
}

/// العنوان الكبير اللي بيصغر مع السكرول (App Store / One UI)
class LargeTitleHeader extends StatelessWidget {
  final String title;
  final String? eyebrow;
  final Widget? trailing;
  final Widget? leading;
  const LargeTitleHeader({super.key, required this.title, this.eyebrow, this.trailing, this.leading});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return SliverPersistentHeader(
      pinned: true,
      delegate: _HeaderDelegate(
        title: title,
        eyebrow: eyebrow,
        trailing: trailing,
        leading: leading,
        top: top,
        p: context.p,
      ),
    );
  }
}

class _HeaderDelegate extends SliverPersistentHeaderDelegate {
  final String title;
  final String? eyebrow;
  final Widget? trailing, leading;
  final double top;
  final P p;
  _HeaderDelegate({required this.title, this.eyebrow, this.trailing, this.leading, required this.top, required this.p});

  @override
  double get maxExtent => top + (eyebrow != null ? 112 : 96);
  @override
  double get minExtent => top + 54;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) {
    final range = maxExtent - minExtent;
    final tt = (shrink / range).clamp(0.0, 1.0);
    final big = Curves.easeOut.transform(1 - tt);
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20 * tt, sigmaY: 20 * tt),
        child: Container(
          decoration: BoxDecoration(
            color: p.bg.withValues(alpha: 0.72 + 0.2 * tt),
            border: Border(bottom: BorderSide(color: p.line.withValues(alpha: tt), width: 0.6)),
          ),
          padding: EdgeInsetsDirectional.only(top: top, start: 20, end: 14),
          child: Stack(
            children: [
              // العنوان الصغير (لما يتقفل)
              Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  height: 54,
                  child: Center(
                    child: Opacity(
                      opacity: ((tt - 0.6) / 0.4).clamp(0.0, 1.0),
                      child: Text(title, style: T.headline),
                    ),
                  ),
                ),
              ),
              if (leading != null)
                PositionedDirectional(start: -6, top: 5, child: leading!),
              if (trailing != null)
                PositionedDirectional(end: 0, bottom: 6 + 6 * big, child: trailing!),
              // العنوان الكبير
              PositionedDirectional(
                start: 0,
                end: 60,
                bottom: 8,
                child: Opacity(
                  opacity: big,
                  child: Transform.translate(
                    offset: Offset(0, 10 * (1 - big)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (eyebrow != null)
                          Text(eyebrow!, style: T.eyebrow.copyWith(color: p.text3)),
                        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.largeTitle.copyWith(color: p.text)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_HeaderDelegate o) =>
      o.title != title || o.eyebrow != eyebrow || o.top != top || o.p != p || o.trailing != trailing;
}

class IconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Widget? badge;
  const IconBtn({super.key, required this.icon, this.onTap, this.badge});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Pressable(
      onTap: onTap,
      radius: 22,
      focusScale: 1.1,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(color: p.tonal, shape: BoxShape.circle),
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Icon(icon, size: 21, color: p.text),
          if (badge != null) PositionedDirectional(top: -2, end: -2, child: badge!),
        ]),
      ),
    );
  }
}

class CountBadge extends StatelessWidget {
  final int n;
  const CountBadge(this.n, {super.key});
  @override
  Widget build(BuildContext context) => AnimatedScale(
        scale: n > 0 ? 1 : 0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutBack,
        child: Container(
          constraints: const BoxConstraints(minWidth: 18),
          height: 18,
          padding: const EdgeInsets.symmetric(horizontal: 5),
          decoration: BoxDecoration(color: context.p.danger, borderRadius: BorderRadius.circular(9)),
          alignment: Alignment.center,
          child: Text('$n', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800)),
        ),
      );
}

/// دخول ناعم للعناصر (بيتلغي لو الجهاز قافل الحركة)
class Reveal extends StatelessWidget {
  final Widget child;
  final int index;
  const Reveal({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + 70 * index.clamp(0, 8)),
      curve: Interval((index.clamp(0, 8) * 70) / (420 + 70 * index.clamp(0, 8)), 1, curve: Curves.easeOutCubic),
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: c),
      ),
      child: child,
    );
  }
}
