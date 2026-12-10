import 'package:flutter/material.dart';

class AppColors {
  // Primary Navy & Text Palette (HTML Reference)
  static const Color primary = Color(0xFF111827); // Primary Dark Text / Slate
  static const Color primaryLight = Color(0xFF1E293B);
  static const Color primaryDark = Color(0xFF0F172A);

  // Cobalt Brand Palette
  static const Color brandBlue = Color(0xFF2563EB); // Primary Cobalt Blue
  static const Color accent = Color(0xFF1D4ED8); // Dark Blue Accent
  static const Color accentLight = Color(0xFF3B82F6);

  // Hero Gradient (#1E3A8A -> #2563EB -> #3B82F6)
  static const Color heroStart = Color(0xFF1E3A8A);
  static const Color heroMiddle = Color(0xFF2563EB);
  static const Color heroEnd = Color(0xFF3B82F6);

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [heroStart, heroMiddle, heroEnd],
    stops: [0.0, 0.55, 1.0],
  );

  static const LinearGradient fabGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brandBlue, accent],
  );

  // Neutrals & Backgrounds
  static const Color background = Color(0xFFF4F6FA); // Main background
  static const Color surface = Color(0xFFFFFFFF); // White cards
  static const Color surfaceVariant = Color(0xFFF3F4F6);

  // Typography Colors
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textMuted = Color(0xFF9CA3AF);

  // Accent Semantic Palette
  static const Color purple = Color(0xFF9333EA);
  static const Color purpleTint = Color(0xFFFAF5FF);
  static const Color blueTint = Color(0xFFEFF6FF);
  static const Color green = Color(0xFF059669);
  static const Color greenTint = Color(0xFFECFDF5);
  static const Color amber = Color(0xFFD97706);
  static const Color amberTint = Color(0xFFFFFBEB);
  static const Color dangerTint = Color(0xFFFEF2F2);
  static const Color dangerBorder = Color(0xFFFECACA);

  // Status & Feedback
  static const Color success = Color(0xFF059669);
  static const Color warning = Color(0xFFD97706);
  static const Color error = Color(0xFFDC2626);
  static const Color info = Color(0xFF2563EB);

  // Dividers & Borders
  static const Color border = Color(0xFFE5E7EB);
  static const Color borderLight = Color(0xFFF3F4F6);

  // Standard Subtle Card Shadow (0 2px 8px low-opacity black)
  static const List<BoxShadow> cardShadow = [
    BoxShadow(
      color: Color(0x0A0F172A),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
  ];

  // Card scanner overlay
  static const Color scannerOverlay = Color(0x99000000);
  static const Color scannerGuide = Color(0xFF38BDF8);
}
