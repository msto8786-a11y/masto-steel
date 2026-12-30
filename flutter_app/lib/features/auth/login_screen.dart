import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/masto_theme.dart';
import '../../core/widgets/masto_shell.dart';

/// شاشة تسجيل الدخول المطابقة تماماً لتصميم الموقع (`src/routes/index.tsx`).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({
    super.key,
    required this.onSubmit,
  });

  final Future<String?> Function(String pin, String token) onSubmit;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _pinCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController();
  bool _loading = false;
  bool _obscureToken = true;
  String? _error;

  @override
  void dispose() {
    _pinCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final err = await widget.onSubmit(_pinCtrl.text.trim(), _tokenCtrl.text.trim());
      if (mounted && err != null) setState(() => _error = err);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0.7, -0.9),
            radius: 1.2,
            colors: [
              MastoColors.primary.withValues(alpha: context.isDark ? 0.14 : 0.08),
              Theme.of(context).scaffoldBackgroundColor,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 120,
                      height: 92,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: MastoColors.primary.withValues(alpha: 0.65), width: 1.8),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.22),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Image.asset(
                        'assets/images/invoice_logo.jpg',
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const MastoBrandMark(size: 64),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('مسطو ستيل', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 2),
                    const Text(
                      'MASTO STEEL',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 4,
                        color: MastoColors.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'نظام إدارة المستودعات والمخزون',
                      style: TextStyle(fontSize: 12, color: context.mastoMutedFg),
                    ),
                    const SizedBox(height: 24),
                    MastoPanel(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'تسجيل دخول الموظفين',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: context.mastoFg),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _pinCtrl,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 4),
                              decoration: const InputDecoration(
                                labelText: 'رمز الدخول (PIN)',
                                prefixIcon: Icon(Icons.key_rounded, color: MastoColors.primary),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل رمز الدخول' : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _tokenCtrl,
                              obscureText: _obscureToken,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 1.5),
                              decoration: InputDecoration(
                                labelText: 'رمز الأمان',
                                prefixIcon: const Icon(Icons.shield_outlined, color: MastoColors.primary),
                                suffixIcon: IconButton(
                                  icon: Icon(_obscureToken ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                                  onPressed: () => setState(() => _obscureToken = !_obscureToken),
                                ),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل رمز الأمان' : null,
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: MastoColors.danger.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: MastoColors.danger.withValues(alpha: 0.4)),
                                ),
                                child: Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: MastoColors.danger, fontSize: 13, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                            const SizedBox(height: 18),
                            ElevatedButton.icon(
                              onPressed: _loading ? null : _handleLogin,
                              icon: _loading
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF14161A)))
                                  : const Icon(Icons.login_rounded),
                              label: const Text('تسجيل الدخول'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
