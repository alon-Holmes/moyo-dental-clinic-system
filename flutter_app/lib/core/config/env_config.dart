import 'package:flutter_dotenv/flutter_dotenv.dart';

class EnvConfig {
  EnvConfig._();

  static const String _defineSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _defineSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String _defineGoogleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const String _defineGoogleAndroidClientId = String.fromEnvironment('GOOGLE_ANDROID_CLIENT_ID');
  static const String _defineOAuthRedirectUrl = String.fromEnvironment(
    'OAUTH_REDIRECT_URL',
    defaultValue: 'com.premiumdental.app://login-callback',
  );
  static const String _defineClinicSlug = String.fromEnvironment(
    'DEFAULT_CLINIC_SLUG',
    defaultValue: 'moyo-dental-main',
  );
  static const String _defineClinicWhatsApp = String.fromEnvironment(
    'CLINIC_WHATSAPP_NUMBER',
    defaultValue: '919876543210',
  );

  static Future<void> load() async {
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      // Optional .env file may be absent in release builds or demo sandbox;
      // --dart-define values or offline demo mode are used safely.
    }
  }

  static String _readEnv(String key, String defineFallback) {
    if (defineFallback.trim().isNotEmpty) return defineFallback.trim();
    if (!dotenv.isInitialized) return '';
    return dotenv.env[key]?.trim() ?? '';
  }

  static String get supabaseUrl => _readEnv('SUPABASE_URL', _defineSupabaseUrl);
  static String get supabaseAnonKey => _readEnv('SUPABASE_ANON_KEY', _defineSupabaseAnonKey);
  static String get googleWebClientId => _readEnv('GOOGLE_WEB_CLIENT_ID', _defineGoogleWebClientId);
  static String get googleAndroidClientId => _readEnv('GOOGLE_ANDROID_CLIENT_ID', _defineGoogleAndroidClientId);
  static String get oauthRedirectUrl => _readEnv('OAUTH_REDIRECT_URL', _defineOAuthRedirectUrl);
  static String get defaultClinicSlug => _readEnv('DEFAULT_CLINIC_SLUG', _defineClinicSlug);
  static String get clinicWhatsAppNumber => _readEnv('CLINIC_WHATSAPP_NUMBER', _defineClinicWhatsApp);

  static bool get isSupabaseConfigured =>
      supabaseUrl.startsWith('https://') &&
      !supabaseUrl.contains('YOUR_PROJECT_REF') &&
      supabaseAnonKey.isNotEmpty &&
      !supabaseAnonKey.contains('YOUR_SUPABASE');

  static bool get isGoogleOAuthConfigured =>
      googleWebClientId.isNotEmpty && !googleWebClientId.contains('YOUR_GOOGLE');
}
