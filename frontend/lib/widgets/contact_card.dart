import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/helpers.dart';
import '../models/contact_model.dart';

class ContactCard extends StatelessWidget {
  final ContactModel contact;
  final VoidCallback? onTap;
  final VoidCallback? onCall;
  final VoidCallback? onEmail;
  final bool showViewButton;

  const ContactCard({
    super.key,
    required this.contact,
    this.onTap,
    this.onCall,
    this.onEmail,
    this.showViewButton = true,
  });

  static const List<Color> _avatarColors = [
    Color(0xFF2563EB), // Cobalt Blue
    Color(0xFF4F46E5), // Indigo
    Color(0xFF1E293B), // Slate 800
    Color(0xFF7C3AED), // Violet
    Color(0xFF059669), // Emerald
  ];

  Color _avatarBgFor(String seed) {
    if (seed.isEmpty) return AppColors.brandBlue;
    final hash = seed.codeUnits.fold<int>(0, (sum, c) => sum + c);
    return _avatarColors[hash % _avatarColors.length];
  }

  @override
  Widget build(BuildContext context) {
    final folder = contact.folderName.trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          hoverColor: AppColors.brandBlue.withValues(alpha: 0.04),
          splashColor: AppColors.brandBlue.withValues(alpha: 0.06),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                _buildLeadingAvatar(),
                const SizedBox(width: 12),

                // Contact Information
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              contact.personName.isNotEmpty
                                  ? contact.personName
                                  : 'Unnamed Contact',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (folder.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.blueTint,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                folder,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.accent,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (contact.companyName.isNotEmpty ||
                          contact.designation.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          contact.companyName.isNotEmpty
                              ? contact.companyName
                              : contact.designation,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      if (contact.phone.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          contact.phone,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Action buttons (Call / Email / View)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (contact.phone.isNotEmpty)
                      _buildActionCircle(
                        icon: LucideIcons.phone,
                        bgColor: AppColors.blueTint,
                        iconColor: AppColors.brandBlue,
                        tooltip: 'Call',
                        onPressed:
                            onCall ?? () => Helpers.launchCall(context, contact.phone),
                      ),
                    if (contact.email.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      _buildActionCircle(
                        icon: LucideIcons.mail,
                        bgColor: AppColors.purpleTint,
                        iconColor: AppColors.purple,
                        tooltip: 'Email',
                        onPressed:
                            onEmail ?? () => Helpers.launchEmail(context, contact.email),
                      ),
                    ],
                    if (showViewButton && onTap != null) ...[
                      const SizedBox(width: 6),
                      _buildActionCircle(
                        icon: LucideIcons.eye,
                        bgColor: AppColors.surfaceVariant,
                        iconColor: const Color(0xFF374151),
                        tooltip: 'View Details',
                        onPressed: onTap!,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLeadingAvatar() {
    final url = contact.cardImageUrl?.trim() ?? '';
    if (url.isNotEmpty) {
      if (url.startsWith('http')) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _buildFallbackAvatar(),
            ),
          ),
        );
      } else if (!kIsWeb && File(url).existsSync()) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Image.file(
              File(url),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _buildFallbackAvatar(),
            ),
          ),
        );
      }
    }
    return _buildFallbackAvatar();
  }

  Widget _buildFallbackAvatar() {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: _avatarBgFor(contact.personName),
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Text(
        Helpers.getInitials(contact.personName),
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _buildActionCircle({
    required IconData icon,
    required Color bgColor,
    required Color iconColor,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: bgColor,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, color: iconColor, size: 15),
          ),
        ),
      ),
    );
  }
}
