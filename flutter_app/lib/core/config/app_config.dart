/// إعدادات الربط مع السيرفر المركزي (Supabase + خادم الويب على Ubuntu VPS).
/// يدعم التمرير عبر `--dart-define` أو استخدام إعدادات السيرفر الافتراضية مباشرة.
class AppConfig {
  AppConfig._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'http://185.216.133.122',
  );

  /// رابط خادم التطبيق (TanStack Start على نفس الـ VPS) لمسارات الموظفين والمساعد الذكي.
  static const String webApiUrl = String.fromEnvironment(
    'WEB_API_URL',
    defaultValue: 'http://185.216.133.122',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJyb2xlIjoiYW5vbiIsImlzcyI6InN1cGFiYXNlIiwiaWF0IjoxNzk3MzU2ODY4LCJleHAiOjIxMTI3MTY4Njh9.3uX-zTIZCaFc5yNB4eYnB0poOBmW5sx6ejICzdJng_g',
  );

  static const String storageBucket = 'warehouse';

  /// مفتاح Gemini API يُحقن سرياً وقت بناء الـ APK عبر GitHub Secrets (--dart-define=GEMINI_API_KEY=...).
  static const String geminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: '',
  );
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 35);
  static const Duration sendTimeout = Duration(seconds: 45);
  static const int maxSyncRetries = 6;
}
