/// إعدادات الربط مع السيرفر المركزي (نفس API الموقع الإلكتروني).
/// مرّر القيم عند البناء عبر `--dart-define` حتى لا تُحفظ المفاتيح داخل الكود.
class AppConfig {
  AppConfig._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://jezbprqtmeduwlbjmuec.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: '',
  );

  static const String storageBucket = 'warehouse';
  static const Duration connectTimeout = Duration(seconds: 12);
  static const Duration receiveTimeout = Duration(seconds: 25);
  static const Duration sendTimeout = Duration(seconds: 40);
  static const int maxSyncRetries = 5;
}
