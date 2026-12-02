import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase Project Configuration.
/// Values are loaded from `frontend/.env` (SUPABASE_URL & SUPABASE_ANON_KEY)
/// or passed via --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
class SupabaseConfig {
  static String get supabaseUrl {
    final envUrl = dotenv.env['SUPABASE_URL']?.trim() ?? '';
    if (envUrl.isNotEmpty) return envUrl;
    return const String.fromEnvironment(
      'SUPABASE_URL',
      defaultValue: 'https://hhhrrjlrqwyeepsacroc.supabase.co',
    );
  }

  static String get supabaseAnonKey {
    final envKey = dotenv.env['SUPABASE_ANON_KEY']?.trim() ?? '';
    if (envKey.isNotEmpty) return envKey;
    return const String.fromEnvironment(
      'SUPABASE_ANON_KEY',
      defaultValue: 'PASTE_YOUR_ANON_OR_PUBLISHABLE_KEY_HERE',
    );
  }

  static const String cardImagesBucket = 'business-cards';

  static bool get isConfigured =>
      !supabaseUrl.contains('YOUR_PROJECT_ID') &&
      !supabaseAnonKey.contains('YOUR_SUPABASE_ANON_KEY') &&
      !supabaseAnonKey.contains('PASTE_YOUR_ANON_OR_PUBLISHABLE_KEY_HERE') &&
      supabaseUrl.startsWith('http');

  static SupabaseClient get client => Supabase.instance.client;
}
