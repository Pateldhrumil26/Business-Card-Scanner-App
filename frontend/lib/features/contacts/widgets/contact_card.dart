import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/constants/app_icons.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/contacts/models/contact_model.dart';
import 'package:frontend/shared/widgets/app_buttons.dart';

class ContactCard extends StatelessWidget {
  final ContactModel contact;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onCall;
  final VoidCallback? onEmail;
  final VoidCallback? onViewDetails;
  final bool showViewButton;
  final bool isSelected;

  const ContactCard({
    super.key,
    required this.contact,
    this.onTap,
    this.onLongPress,
    this.onCall,
    this.onEmail,
    this.onViewDetails,
    this.showViewButton = true,
    this.isSelected = false,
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
        color: isSelected
            ? AppColors.blueTint.withValues(alpha: 0.45)
            : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected ? AppColors.brandBlue : AppColors.border,
          width: isSelected ? 1.5 : 1,
        ),
        boxShadow: AppColors.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(16),
          hoverColor: AppColors.brandBlue.withValues(alpha: 0.04),
          splashColor: AppColors.brandBlue.withValues(alpha: 0.06),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _buildLeadingAvatar(),
                    if (isSelected)
                      Positioned(
                        right: -3,
                        bottom: -3,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: AppColors.brandBlue,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.check,
                            size: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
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
                      AppCircleIconButton(
                        icon: AppIcons.phone,
                        backgroundColor: AppColors.blueTint,
                        iconColor: AppColors.brandBlue,
                        tooltip: 'Call',
                        iconSize: 15,
                        onPressed:
                            onCall ?? () => Helpers.launchCall(context, contact.phone),
                      ),
                    if (contact.email.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      AppCircleIconButton(
                        icon: AppIcons.email,
                        backgroundColor: AppColors.purpleTint,
                        iconColor: AppColors.purple,
                        tooltip: 'Email',
                        iconSize: 15,
                        onPressed:
                            onEmail ?? () => Helpers.launchEmail(context, contact.email),
                      ),
                    ],
                    if (showViewButton && (onViewDetails != null || onTap != null)) ...[
                      const SizedBox(width: 6),
                      AppCircleIconButton(
                        icon: AppIcons.view,
                        backgroundColor: AppColors.surfaceVariant,
                        iconColor: const Color(0xFF374151),
                        tooltip: 'View Details',
                        iconSize: 15,
                        onPressed: onViewDetails ?? onTap!,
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
}
