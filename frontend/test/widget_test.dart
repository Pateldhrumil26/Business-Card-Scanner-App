
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/constants/app_constants.dart';
import 'package:frontend/main.dart';

void main() {
  testWidgets('App renders splash screen branding', (WidgetTester tester) async {
    await tester.pumpWidget(const BusinessCardScannerApp());
    expect(find.text(AppConstants.appName), findsOneWidget);
    expect(find.text(AppConstants.appTagline), findsOneWidget);
    // Unmount SplashScreen and advance past its 1500ms timer cleanly.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
