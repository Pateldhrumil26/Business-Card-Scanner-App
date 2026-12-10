import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/helpers.dart';
import '../models/contact_model.dart';
import '../screens/contacts/contact_details_screen.dart';
import 'pressable_scale.dart';
import 'whatsapp_icon.dart';

void showContactQuickDetailSheet(BuildContext context, ContactModel contact) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    barrierColor: const Color(0x730F172A),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Drag Handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD1D5DB),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Header: Avatar + Name + Designation + Company + Close
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.brandBlue,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        Helpers.getInitials(contact.personName),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            contact.personName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (contact.designation.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              contact.designation,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.brandBlue,
                              ),
                            ),
                          ],
                          if (contact.companyName.trim().isNotEmpty) ...[
                            const SizedBox(height: 1),
                            Text(
                              contact.companyName,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Material(
                      color: AppColors.surfaceVariant,
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: () => Navigator.of(ctx).pop(),
                        customBorder: const CircleBorder(),
                        child: const SizedBox(
                          width: 32,
                          height: 32,
                          child: Icon(
                            LucideIcons.x,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 4-Button Quick Action Row (Call, WhatsApp, Email, Copy)
                Row(
                  children: [
                    Expanded(
                      child: _buildActionBtn(
                        iconWidget: const Icon(
                          LucideIcons.phone,
                          size: 16,
                          color: AppColors.accent,
                        ),
                        label: 'Call',
                        bgColor: AppColors.blueTint,
                        fgColor: AppColors.accent,
                        onTap: () {
                          if (contact.phone.trim().isNotEmpty) {
                            Helpers.launchCall(context, contact.phone);
                          } else {
                            Helpers.showSnackBar(
                              context,
                              'No phone number saved',
                              isWarning: true,
                            );
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildActionBtn(
                        iconWidget: const WhatsAppIcon(
                          size: 16,
                          color: Color(0xFF047857),
                        ),
                        label: 'WhatsApp',
                        bgColor: AppColors.greenTint,
                        fgColor: const Color(0xFF047857),
                        onTap: () => Helpers.launchWhatsApp(context, contact.phone),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildActionBtn(
                        iconWidget: const Icon(
                          LucideIcons.mail,
                          size: 16,
                          color: Color(0xFF7E22CE),
                        ),
                        label: 'Email',
                        bgColor: AppColors.purpleTint,
                        fgColor: const Color(0xFF7E22CE),
                        onTap: () {
                          if (contact.email.trim().isNotEmpty) {
                            Helpers.launchEmail(context, contact.email);
                          } else {
                            Helpers.showSnackBar(
                              context,
                              'No email address saved',
                              isWarning: true,
                            );
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildActionBtn(
                        iconWidget: const Icon(
                          LucideIcons.copy,
                          size: 16,
                          color: Color(0xFF374151),
                        ),
                        label: 'Copy',
                        bgColor: AppColors.surfaceVariant,
                        fgColor: const Color(0xFF374151),
                        onTap: () {
                          final lines = <String>[
                            if (contact.personName.trim().isNotEmpty)
                              contact.personName.trim(),
                            if (contact.designation.trim().isNotEmpty)
                              contact.designation.trim(),
                            if (contact.companyName.trim().isNotEmpty)
                              contact.companyName.trim(),
                            if (contact.phone.trim().isNotEmpty)
                              contact.phone.trim(),
                            if (contact.email.trim().isNotEmpty)
                              contact.email.trim(),
                            if (contact.website.trim().isNotEmpty)
                              contact.website.trim(),
                          ];
                          Clipboard.setData(
                            ClipboardData(text: lines.join(' • ')),
                          );
                          Helpers.showSnackBar(
                            context,
                            'Contact details copied!',
                            isSuccess: true,
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Dark Slate Scanned Business Card Preview
                GestureDetector(
                  onTap: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ContactDetailsScreen(contact: contact),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'SCANNED BUSINESS CARD • FRONT OCR',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.6,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Verified',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF6EE7B7),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          contact.companyName.isNotEmpty
                              ? contact.companyName
                              : contact.personName,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          [
                            contact.personName,
                            if (contact.designation.isNotEmpty) contact.designation,
                          ].join(' • '),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFCBD5E1),
                          ),
                        ),
                        if (contact.phone.isNotEmpty ||
                            contact.website.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            [
                              if (contact.phone.isNotEmpty) contact.phone,
                              if (contact.website.isNotEmpty) contact.website,
                            ].join(' • '),
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF93C5FD),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Structured Details Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      if (contact.phone.isNotEmpty)
                        _buildDetailRow('Phone', contact.phone),
                      if (contact.email.isNotEmpty) ...[
                        if (contact.phone.isNotEmpty) const SizedBox(height: 9),
                        _buildDetailRow('Email', contact.email),
                      ],
                      if (contact.website.isNotEmpty) ...[
                        const SizedBox(height: 9),
                        _buildDetailRow('Website', contact.website),
                      ],
                      if (contact.address.isNotEmpty) ...[
                        const SizedBox(height: 9),
                        _buildDetailRow('Address', contact.address),
                      ],
                      const SizedBox(height: 9),
                      _buildDetailRow(
                        'Folder',
                        contact.folderName.isNotEmpty
                            ? contact.folderName
                            : 'Unassigned',
                        valueColor: AppColors.brandBlue,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Subtle action to open full Contact Details screen (Edit / Delete / Zoom Card)
                PressableScale(
                  onTap: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ContactDetailsScreen(contact: contact),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.eye, size: 15, color: AppColors.brandBlue),
                        SizedBox(width: 7),
                        Text(
                          'Open Full Card Profile & Edit',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.brandBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

Widget _buildActionBtn({
  required Widget iconWidget,
  required String label,
  required Color bgColor,
  required Color fgColor,
  required VoidCallback onTap,
}) {
  return PressableScale(
    onTap: onTap,
    pressedScale: 0.95,
    child: Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              iconWidget,
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: fgColor,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _buildDetailRow(String label, String value, {Color? valueColor}) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
      ),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.right,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: valueColor ?? AppColors.textPrimary,
          ),
        ),
      ),
    ],
  );
}
