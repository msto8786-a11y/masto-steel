import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/masto_theme.dart';

/// شاشة ترحيبية متحركة (Animated Splash Screen) بهوية وشعار شركة مسطو ستيل الرسمي.
/// - تدخل بتدرج كحلي داكن وزخارف هندسية نحاسية مطابقة للهوية البصرية والفاتورة.
/// - تظهر الشعار الرسمي بحركة تكبير وتوهّج ناعم، ثم يمتد الخط النحاسي واسم الشركة.
class MastoSplashScreen extends StatefulWidget {
  const MastoSplashScreen({
    super.key,
    required this.onFinished,
    this.duration = const Duration(milliseconds: 2100),
  });

  final VoidCallback onFinished;
  final Duration duration;

  @override
  State<MastoSplashScreen> createState() => _MastoSplashScreenState();
}

class _MastoSplashScreenState extends State<MastoSplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _glowPulse;
  late final Animation<double> _lineWidth;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _titleOpacity;
  late final Animation<double> _progress;
  Timer? _doneTimer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1750),
    );

    _logoScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.0, 0.55, curve: Curves.easeOutBack)),
    );
    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.0, 0.42, curve: Curves.easeOut)),
    );
    _glowPulse = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.2, 0.75, curve: Curves.easeOut)),
    );
    _lineWidth = Tween<double>(begin: 0.0, end: 132.0).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.32, 0.72, curve: Curves.easeOutCubic)),
    );
    _titleSlide = Tween<Offset>(begin: const Offset(0, 0.35), end: Offset.zero).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.4, 0.82, curve: Curves.easeOutCubic)),
    );
    _titleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.4, 0.82, curve: Curves.easeOut)),
    );
    _progress = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: const Interval(0.15, 1.0, curve: Curves.easeInOutCubic)),
    );

    _ctrl.forward();
    _doneTimer = Timer(widget.duration, () {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _doneTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              Color(0xFF0A1D2B),
              Color(0xFF0D2537),
              Color(0xFF07131D),
            ],
          ),
        ),
        child: Stack(
          children: [
            // زخرفة زاوية علوية نحاسية وكحلية مطابقة لهوية مسطو ستيل
            Positioned(
              top: -40,
              right: -40,
              child: Transform.rotate(
                angle: -0.78,
                child: Container(
                  width: 140,
                  height: 22,
                  color: const Color(0xFFC25A1A).withValues(alpha: 0.85),
                ),
              ),
            ),
            Positioned(
              bottom: -60,
              left: -60,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFC25A1A).withValues(alpha: 0.16),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (_, __) => Column(
                  children: [
                    const Spacer(flex: 2),
                    // توهج + بطاقة الشعار الرسمي
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 200,
                          height: 200,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                MastoColors.primary.withValues(alpha: 0.24 * _glowPulse.value),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                        Opacity(
                          opacity: _logoOpacity.value.clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: _logoScale.value,
                            child: Container(
                              width: 162,
                              height: 126,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: const Color(0xFFC25A1A).withValues(alpha: 0.75),
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.38),
                                    blurRadius: 28,
                                    offset: const Offset(0, 12),
                                  ),
                                  BoxShadow(
                                    color: const Color(0xFFC25A1A).withValues(alpha: 0.22 * _glowPulse.value),
                                    blurRadius: 24,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: Image.asset(
                                'assets/images/invoice_logo.jpg',
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => const Center(
                                  child: Text(
                                    'MASTO\nSTEEL',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF0D2537),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    // خط نحاسي يمتد تدريجياً
                    Container(
                      width: _lineWidth.value,
                      height: 3,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        gradient: const LinearGradient(
                          colors: [
                            Color(0x00C25A1A),
                            Color(0xFFE07024),
                            Color(0x00C25A1A),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    // اسم الشركة مع انزلاق ناعم
                    SlideTransition(
                      position: _titleSlide,
                      child: Opacity(
                        opacity: _titleOpacity.value.clamp(0.0, 1.0),
                        child: Column(
                          children: [
                            const Text(
                              'شركة مسطو ستيل',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 0.4,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'لتجارة المعادن',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFE8823A),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'MASTO STEEL  •  نظام إدارة المستودعات',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.65),
                                letterSpacing: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(flex: 2),
                    // شريط تحميل أنيق بالأسفل
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 64),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: _progress.value,
                          minHeight: 4,
                          backgroundColor: Colors.white.withValues(alpha: 0.12),
                          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFE8823A)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'جاري تجهيز البيانات...',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.55),
                      ),
                    ),
                    const SizedBox(height: 28),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
