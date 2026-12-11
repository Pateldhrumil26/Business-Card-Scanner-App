import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:frontend/shared/widgets/app_toast.dart';
import 'package:frontend/core/constants/app_colors.dart';

class Helpers {
  // Show premium floating toast (with SnackBar fallback if no Overlay exists)
  static void showSnackBar(
    BuildContext context,
    String message, {
    bool isError = false,
    bool isSuccess = false,
    bool isWarning = false,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay != null) {
      final ToastType type = isError
          ? ToastType.error
          : isWarning
              ? ToastType.warning
              : isSuccess
                  ? ToastType.success
                  : ToastType.info;
      CustomToast.show(context, message, type: type);
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final Color bgColor = isError
        ? AppColors.error
        : isSuccess
            ? AppColors.success
            : AppColors.primaryDark;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
        ),
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(milliseconds: 2600),
      ),
    );
  }

  // Dial Phone Number
  static Future<void> launchCall(BuildContext context, String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^\d+]'), '');
    final Uri url = Uri.parse('tel:$clean');
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url);
      } else {
        if (context.mounted) {
          showSnackBar(context, 'Cannot launch dialer for $phone', isError: true);
        }
      }
    } catch (e) {
      if (context.mounted) {
        showSnackBar(context, 'Failed to launch call: $e', isError: true);
      }
    }
  }

  // Open WhatsApp Chat
  static Future<void> launchWhatsApp(BuildContext context, String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.isEmpty) {
      showSnackBar(context, 'No phone number available for WhatsApp', isWarning: true);
      return;
    }
    final Uri url = Uri.parse('https://wa.me/$digits');
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) {
        showSnackBar(context, 'Cannot open WhatsApp: $e', isError: true);
      }
    }
  }

  // Send Email
  static Future<void> launchEmail(BuildContext context, String email) async {
    final Uri url = Uri.parse('mailto:$email');
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url);
      } else {
        if (context.mounted) {
          showSnackBar(context, 'Cannot open email app for $email', isError: true);
        }
      }
    } catch (e) {
      if (context.mounted) {
        showSnackBar(context, 'Failed to open email: $e', isError: true);
      }
    }
  }

  // Open Website
  static Future<void> launchWeb(BuildContext context, String website) async {
    String cleanUrl = website.trim();
    if (!cleanUrl.startsWith('http://') && !cleanUrl.startsWith('https://')) {
      cleanUrl = 'https://$cleanUrl';
    }
    final Uri url = Uri.parse(cleanUrl);
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        if (context.mounted) {
          showSnackBar(context, 'Cannot open URL $website', isError: true);
        }
      }
    } catch (e) {
      if (context.mounted) {
        showSnackBar(context, 'Failed to open web link: $e', isError: true);
      }
    }
  }

  // Format initials from name
  static String getInitials(String name) {
    if (name.trim().isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }
}
