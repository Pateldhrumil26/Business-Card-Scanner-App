import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase Project Configuration.
/// Values are loaded from `frontend/.env` (SUPABASE_URL & SUPABASE_ANON_KEY),
/// with safe fallback to --dart-define or default project credentials.
class SupabaseConfig {
  static const String _defaultUrl = 'https://kcjmghqmsupzjbgbckog.supabase.co';
  static const String _defaultAnonKey = 'sb_publishable_hFi-gB6n5v0DFZ2rIRau3g_4luY44JF';

  static String get supabaseUrl {
    if (dotenv.isInitialized) {
      final envUrl = dotenv.env['SUPABASE_URL']?.trim() ?? '';
      if (envUrl.isNotEmpty) return envUrl;
    }
    const definedUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
    return definedUrl.isNotEmpty ? definedUrl : _defaultUrl;
  }

  static String get supabaseAnonKey {
    if (dotenv.isInitialized) {
      final envKey = dotenv.env['SUPABASE_ANON_KEY']?.trim() ?? '';
      if (envKey.isNotEmpty) return envKey;
    }
    const definedKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');
    return definedKey.isNotEmpty ? definedKey : _defaultAnonKey;
  }

  static const String cardImagesBucket = 'business-cards';

  static bool get isConfigured =>
      !supabaseUrl.contains('YOUR_PROJECT_ID') &&
      !supabaseAnonKey.contains('YOUR_SUPABASE_ANON_KEY') &&
      !supabaseAnonKey.contains('PASTE_YOUR_ANON_OR_PUBLISHABLE_KEY_HERE') &&
      supabaseUrl.startsWith('http');

  static SupabaseClient get client => Supabase.instance.client;
}
