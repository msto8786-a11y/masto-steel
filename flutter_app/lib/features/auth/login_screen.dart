import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/masto_theme.dart';

/// شاشة تسجيل الدخول برمز PIN ورمز الأمان (مطابقة لموقع الويب).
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
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: MastoColors.navy,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'MS',
                      style: TextStyle(color: MastoColors.copperLight, fontSize: 28, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('مسطو ستيل', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                  const Text(
                    'MASTO STEEL',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 4, color: MastoColors.copper),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextFormField(
                              controller: _pinCtrl,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              decoration: const InputDecoration(
                                labelText: 'رمز الدخول (PIN)',
                                prefixIcon: Icon(Icons.key_rounded),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل رمز الدخول' : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _tokenCtrl,
                              obscureText: true,
                              textAlign: TextAlign.center,
                              decoration: const InputDecoration(
                                labelText: 'رمز الأمان',
                                prefixIcon: Icon(Icons.shield_outlined),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'أدخل رمز الأمان' : null,
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: MastoColors.danger, fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ],
                            const SizedBox(height: 18),
                            ElevatedButton.icon(
                              onPressed: _loading ? null : _handleLogin,
                              icon: _loading
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.login_rounded),
                              label: const Text('تسجيل الدخول'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
