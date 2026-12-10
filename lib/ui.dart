import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'store.dart';

class C {
  static const bg = Color(0xFF05101A);
  static const bg2 = Color(0xFF0D2230);
  static const glass = Color(0x14FFFFFF);
  static const glassHi = Color(0x24FFFFFF);
  static const border = Color(0x22FFFFFF);
  static const accent = Color(0xFF5ED6C1);
  static const gold = Color(0xFFE8C77A);
  static const violet = Color(0xFF8C7CF0);
  static const muted = Color(0xFF93A8B6);
  static const ink = Color(0xFF05101A);
}

/// خلفية متحركة: دواير ألوان ناعمة بتتحرك ببطء
class AnimatedBg extends StatefulWidget {
  final Widget child;
  const AnimatedBg({super.key, required this.child});
  @override
  State<AnimatedBg> createState() => _AnimatedBgState();
}

class _AnimatedBgState extends State<AnimatedBg> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 30))
    ..repeat();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: c,
              builder: (_, __) => CustomPaint(painter: _BlobPainter(c.value)),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _BlobPainter extends CustomPainter {
  final double v;
  _BlobPainter(this.v);

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B2A38), C.bg],
        ).createShader(Offset.zero & s),
    );
    final a = v * 2 * math.pi;
    void blob(Color color, double x, double y, double r) {
      final center = Offset(s.width * x, s.height * y);
      final radius = r * math.max(s.width, s.height);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }

    blob(C.accent.withValues(alpha: 0.16), 0.2 + 0.12 * math.sin(a), 0.15 + 0.08 * math.cos(a), 0.45);
    blob(C.violet.withValues(alpha: 0.12), 0.85 + 0.1 * math.cos(a * 2), 0.45 + 0.12 * math.sin(a), 0.4);
    blob(C.gold.withValues(alpha: 0.08), 0.4 + 0.15 * math.sin(a + 2), 0.95 + 0.06 * math.cos(a * 2), 0.42);
  }

  @override
  bool shouldRepaint(_BlobPainter o) => o.v != v;
}

/// أي حاجة تتضغط: بتكبر وتنوّر لما الريموت يقف عليها، وتصغر لما تتداس
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool autofocus;
  final double radius;
  final Color? glow;
  final double focusScale;
  final EdgeInsets padding;
  final Color? color;
  final Gradient? gradient;
  final Color? borderColor;
  final FocusNode? focusNode;

  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.autofocus = false,
    this.radius = 20,
    this.glow,
    this.focusScale = 1.03,
    this.padding = EdgeInsets.zero,
    this.color,
    this.gradient,
    this.borderColor,
    this.focusNode,
  });

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool focused = false, pressed = false, hover = false;

  void _tap() {
    if (widget.onTap == null) return;
    HapticFeedback.selectionClick();
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final glow = widget.glow ?? C.accent;
    final active = focused || hover;
    return FocusableActionDetector(
      enabled: widget.onTap != null,
      autofocus: widget.autofocus,
      focusNode: widget.focusNode,
      mouseCursor: widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      onShowHoverHighlight: (v) => setState(() => hover = v),
      onFocusChange: (v) {
        setState(() => focused = v);
        if (v) Scrollable.ensureVisible(context, alignment: 0.5, duration: const Duration(milliseconds: 300));
      },
      actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => _tap())},
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => setState(() => pressed = true),
        onTapUp: (_) => setState(() => pressed = false),
        onTapCancel: () => setState(() => pressed = false),
        onTap: widget.onTap == null ? null : _tap,
        child: AnimatedScale(
          scale: pressed ? 0.96 : (focused ? widget.focusScale : 1),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: widget.padding,
            decoration: BoxDecoration(
              color: widget.gradient == null ? (widget.color ?? (active ? C.glassHi : C.glass)) : null,
              gradient: widget.gradient,
              borderRadius: BorderRadius.circular(widget.radius),
              border: Border.all(
                color: focused ? Colors.white : (widget.borderColor ?? C.border),
                width: focused ? 2.5 : 1,
              ),
              boxShadow: focused
                  ? [BoxShadow(color: glow.withValues(alpha: 0.45), blurRadius: 28, spreadRadius: 1)]
                  : const [],
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// كارت زجاج ثابت
class Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? border;
  final Gradient? gradient;
  const Glass({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.border, this.gradient});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: gradient == null ? C.glass : null,
          gradient: gradient,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: border ?? C.border),
        ),
        child: child,
      );
}

/// زرار رئيسي: بيتحول لشريط تقدّم وقت التنزيل
class ActionBtn extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color color;
  final VoidCallback? onTap;
  final Busy? busy;
  final bool autofocus;
  final bool compact;
  final bool outline;

  const ActionBtn({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.onTap,
    this.busy,
    this.autofocus = false,
    this.compact = false,
    this.outline = false,
  });

  @override
  Widget build(BuildContext context) {
    final h = compact ? 44.0 : 54.0;
    if (busy != null) {
      final p = busy!.progress;
      return Container(
        height: h,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            if (p != null)
              TweenAnimationBuilder<double>(
                tween: Tween(end: p / 100),
                duration: const Duration(milliseconds: 300),
                builder: (_, v, __) => FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: v.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0.85)]),
                    ),
                  ),
                ),
              )
            else
              Container(color: color.withValues(alpha: 0.25))
                  .animate(onPlay: (c) => c.repeat())
                  .shimmer(duration: 1200.ms, color: Colors.white24),
            Center(
              child: Text(
                busy!.label,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: compact ? 13 : 15),
              ),
            ),
          ],
        ),
      );
    }
    final disabled = onTap == null;
    return Pressable(
      autofocus: autofocus,
      onTap: onTap,
      radius: 16,
      glow: color,
      focusScale: 1.06,
      gradient: disabled || outline
          ? null
          : LinearGradient(colors: [color, Color.lerp(color, Colors.white, 0.18)!]),
      color: disabled ? Colors.white10 : (outline ? Colors.transparent : null),
      borderColor: outline ? color.withValues(alpha: 0.6) : Colors.transparent,
      child: SizedBox(
        height: h - 2,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 22),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: compact ? 18 : 21, color: disabled ? C.muted : (outline ? color : C.ink)),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: compact ? 14 : 16,
                    color: disabled ? C.muted : (outline ? color : C.ink),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// أيقونة التطبيق من النت، بتوهج بلونه
class AppIcon extends StatelessWidget {
  final AppItem app;
  final double size;
  final bool glow;
  const AppIcon({super.key, required this.app, this.size = 64, this.glow = false});

  @override
  Widget build(BuildContext context) => Hero(
        tag: 'icon-${app.id}',
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * 0.26),
            boxShadow: glow
                ? [BoxShadow(color: app.color.withValues(alpha: 0.5), blurRadius: size * 0.5, spreadRadius: 2)]
                : const [],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(size * 0.26),
            child: Image.network(
              app.icon,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                color: app.color.withValues(alpha: 0.2),
                child: Icon(Icons.apps_rounded, color: app.color, size: size * 0.5),
              ),
            ),
          ),
        ),
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Pill(this.text, {super.key, this.color = C.muted, this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
            Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700, height: 1.3)),
          ],
        ),
      );
}

/// زرار أيقونة دايري
class RoundBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool spinning;
  final bool autofocus;
  const RoundBtn({super.key, required this.icon, this.onTap, this.tooltip, this.spinning = false, this.autofocus = false});

  @override
  Widget build(BuildContext context) {
    Widget ic = Icon(icon, size: 22);
    if (spinning) ic = ic.animate(onPlay: (c) => c.repeat()).rotate(duration: 900.ms);
    final btn = Pressable(
      onTap: onTap,
      autofocus: autofocus,
      radius: 40,
      focusScale: 1.12,
      child: SizedBox(width: 46, height: 46, child: Center(child: ic)),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}

/// كارت تحميل بيلمع
class Skeleton extends StatelessWidget {
  final double height;
  const Skeleton({super.key, this.height = 190});
  @override
  Widget build(BuildContext context) => Container(
        height: height,
        decoration: BoxDecoration(color: C.glass, borderRadius: BorderRadius.circular(22)),
      ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1400.ms, color: Colors.white10);
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 12),
        child: Row(
          children: [
            Container(width: 4, height: 20, decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(4))),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

/// صفحة بنفس الخلفية + انتقال ناعم
Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 450),
      reverseTransitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) {
        final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(curved),
            child: child,
          ),
        );
      },
    );
