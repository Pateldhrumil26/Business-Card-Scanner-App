import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/core/constants/app_constants.dart';
import 'package:frontend/core/constants/app_theme.dart';
import 'package:frontend/features/admin/providers/admin_provider.dart';
import 'package:frontend/features/auth/providers/auth_provider.dart';
import 'package:frontend/features/contacts/providers/contact_provider.dart';
import 'package:frontend/features/dashboard/providers/dashboard_provider.dart';
import 'package:frontend/features/scanner/providers/scan_provider.dart';
import 'package:frontend/features/subscription/providers/subscription_provider.dart';
import 'package:frontend/features/qr_scanner/providers/qr_scanner_provider.dart';
import 'package:frontend/features/qr_scanner/providers/qr_history_provider.dart';
import 'package:frontend/features/qr_scanner/providers/qr_generator_provider.dart';
import 'package:frontend/features/document_scanner/providers/document_provider.dart';
import 'package:frontend/features/expo_finder/providers/expo_provider.dart';
import 'package:frontend/features/auth/screens/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('[FlutterError]: ${details.exceptionAsString()}');
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint('[Unhandled Async Error]: $error\n$stack');
    return true;
  };

  // Load .env file safely (never block app launch if missing in release bundle)
  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    debugPrint('[dotenv load warning]: $e');
  }

  // Initialize Supabase safely
  try {
    await Supabase.initialize(
      url: SupabaseConfig.supabaseUrl,
      anonKey: SupabaseConfig.supabaseAnonKey,
    );
  } catch (e) {
    debugPrint('[Supabase initialize error]: $e');
  }

  // Set preferred screen orientations and system UI style
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  runApp(const BusinessCardScannerApp());
}

class BusinessCardScannerApp extends StatelessWidget {
  const BusinessCardScannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ContactProvider()),
        ChangeNotifierProvider(create: (_) => ScanProvider()),
        ChangeNotifierProvider(create: (_) => DashboardProvider()),
        ChangeNotifierProvider(create: (_) => AdminProvider()),
        ChangeNotifierProvider(create: (_) => SubscriptionProvider()),
        ChangeNotifierProvider(create: (_) => QrScannerProvider()),
        ChangeNotifierProvider(create: (_) => QrHistoryProvider()),
        ChangeNotifierProvider(create: (_) => QrGeneratorProvider()),
        ChangeNotifierProvider(create: (_) => DocumentProvider()),
        ChangeNotifierProvider(create: (_) => ExpoProvider()),
      ],
      child: MaterialApp(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const SplashScreen(),
      ),
    );
  }
}
