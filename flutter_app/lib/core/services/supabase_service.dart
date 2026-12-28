import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/env_config.dart';

class SupabaseService {
  SupabaseService._();

  static bool _initialized = false;

  static bool get isReady => _initialized && EnvConfig.isSupabaseConfigured;

  static SupabaseClient? get clientOrNull => isReady ? Supabase.instance.client : null;

  static Future<void> initializeIfConfigured() async {
    if (_initialized || !EnvConfig.isSupabaseConfigured) return;
    await Supabase.initialize(
      url: EnvConfig.supabaseUrl,
      publishableKey: EnvConfig.supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
    _initialized = true;
  }
}
