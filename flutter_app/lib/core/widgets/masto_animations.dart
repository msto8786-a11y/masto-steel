import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/masto_theme.dart';

/// انتقال سلس وسريع بين الشاشات (RTL Slide + Fade — 220ms).
class MastoPageTransitionsBuilder extends PageTransitionsBuilder {
  const MastoPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(-0.06, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

/// تأثير انضغاط لمسي ناعم (`scale 0.96`) مع اهتزاز خفيف (`HapticFeedback`).
class MastoTapScale extends StatefulWidget {
  const MastoTapScale({
    super.key,
    required this.child,
    this.onTap,
    this.haptic = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool haptic;

  @override
  State<MastoTapScale> createState() => _MastoTapScaleState();
}

class _MastoTapScaleState extends State<MastoTapScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: () {
        if (widget.haptic) HapticFeedback.lightImpact();
        widget.onTap?.call();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.965 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// ظهور متدرّج ناعم للبطاقات (Fade + Slide Up).
class MastoFadeSlideIn extends StatelessWidget {
  const MastoFadeSlideIn({
    super.key,
    required this.child,
    this.delayMs = 0,
  });

  final Widget child;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final totalMs = 260 + delayMs.clamp(0, 400);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: totalMs),
      curve: Curves.easeOutCubic,
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, (1 - v) * 14),
          child: c,
        ),
      ),
      child: child,
    );
  }
}

/// عدّاد أرقام متحرك بنعومة للإحصائيات.
class MastoAnimatedNumber extends StatelessWidget {
  const MastoAnimatedNumber({
    super.key,
    required this.value,
    required this.formatter,
    this.style,
  });

  final double value;
  final String Function(double v) formatter;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text(formatter(v), style: style),
    );
  }
}

/// هيكل تحميل متوهّج (Shimmer Skeleton) خفيف بدون أي مكتبات خارجية.
class MastoShimmerBox extends StatefulWidget {
  const MastoShimmerBox({super.key, this.height = 68, this.borderRadius = 14});
  final double height;
  final double borderRadius;

  @override
  State<MastoShimmerBox> createState() => _MastoShimmerBoxState();
}

class _MastoShimmerBoxState extends State<MastoShimmerBox> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => Container(
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          color: Color.lerp(context.mastoCard, context.mastoSecondary, _ctrl.value),
          border: Border.all(color: context.mastoBorder),
        ),
      ),
    );
  }
}
