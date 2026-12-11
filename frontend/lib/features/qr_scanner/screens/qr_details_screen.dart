import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/contacts/models/contact_model.dart';
import 'package:frontend/features/contacts/providers/contact_provider.dart';
import 'package:frontend/features/qr_scanner/models/qr_extraction_model.dart';
import 'package:frontend/features/qr_scanner/services/qr_ai_service.dart';

class QrDetailsScreen extends StatefulWidget {
  final String rawValue;
  final String barcodeFormat;
  final QrExtractionModel extraction;

  const QrDetailsScreen({
    super.key,
    required this.rawValue,
    required this.barcodeFormat,
    required this.extraction,
  });

  @override
  State<QrDetailsScreen> createState() => _QrDetailsScreenState();
}

class _QrDetailsScreenState extends State<QrDetailsScreen> {
  bool _obscureWifiPassword = true;
  bool _isSavingContact = false;
  bool _isAnalyzingAi = false;
  late QrExtractionModel _extraction;

  @override
  void initState() {
    super.initState();
    _extraction = widget.extraction;
  }

  Future<void> _analyzeWithGemini() async {
    setState(() => _isAnalyzingAi = true);
    try {
      final aiResult = await QrAiService.extractWithGemini(
        rawValue: widget.rawValue,
        barcodeFormat: widget.barcodeFormat,
      );
      if (!mounted) return;
      setState(() => _extraction = aiResult);
      Helpers.showSnackBar(context, 'Analyzed with Gemini AI!', isSuccess: true);
    } catch (e) {
      if (mounted) {
        Helpers.showSnackBar(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isAnalyzingAi = false);
    }
  }

  Future<void> _copyText(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      Helpers.showSnackBar(context, '$label copied to clipboard', isSuccess: true);
    }
  }

  Future<void> _launchSafeUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      Helpers.showSnackBar(context, 'Invalid or unsupported URL', isError: true);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Open External Website?'),
        content: Text(
          'You are about to open an external link:\n\n$rawUrl\n\nOnly proceed if you trust this source.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Open'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _saveAsContact() async {
    final cm = _extraction.contactMapping;
    if (!cm.hasAnyContactData) {
      Helpers.showSnackBar(context, 'No contact details found to save.', isError: true);
      return;
    }

    setState(() => _isSavingContact = true);
    try {
      final contactProvider = Provider.of<ContactProvider>(context, listen: false);
      final contact = ContactModel(
        id: '',
        personName: cm.fullName.isNotEmpty ? cm.fullName : widget.extraction.title,
        companyName: cm.company,
        designation: cm.jobTitle,
        phone: cm.phone,
        email: cm.email,
        website: cm.website,
        address: cm.address,
        notes: cm.notes,
        createdAt: DateTime.now(),
      );

      final duplicate = await contactProvider.findDuplicateContact(
        phone: contact.phone,
        email: contact.email,
      );
      if (duplicate != null) {
        if (mounted) {
          Helpers.showSnackBar(
            context,
            'Contact already exists (${duplicate.personName})',
            isError: true,
          );
        }
        return;
      }

      final saved = await contactProvider.createContact(contact);
      if (!mounted) return;
      if (saved) {
        Helpers.showSnackBar(context, 'Contact saved to CRM!', isSuccess: true);
      } else {
        Helpers.showSnackBar(
          context,
          contactProvider.errorMessage ?? 'Failed to save contact',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingContact = false);
    }
  }

  IconData _categoryIcon(String cat) {
    switch (cat) {
      case 'contact':
        return Icons.person_outline;
      case 'payment_upi':
        return Icons.currency_rupee_rounded;
      case 'wifi':
        return Icons.wifi_rounded;
      case 'url':
        return Icons.language_rounded;
      case 'product':
        return Icons.inventory_2_outlined;
      case 'event_badge':
        return Icons.event_available_outlined;
      default:
        return Icons.text_snippet_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ext = _extraction;
    final cm = ext.contactMapping;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Scanned Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            onPressed: () => Share.share(widget.rawValue),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.brandBlue.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _categoryIcon(ext.category),
                      color: AppColors.brandBlue,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ext.title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (ext.subtitle.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            ext.subtitle,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          children: [
                            _tag(ext.category.toUpperCase()),
                            _tag(widget.barcodeFormat),
                            if (ext.usedAi) _tag('GEMINI AI'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Extracted Fields
            if (ext.fields.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Extracted Information',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...ext.fields.map((f) {
                      final isWifiPassword = ext.category == 'wifi' &&
                          f.label.toLowerCase().contains('password');
                      final displayValue = (isWifiPassword && _obscureWifiPassword)
                          ? '••••••••'
                          : f.value;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    f.label,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  SelectableText(
                                    displayValue,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isWifiPassword)
                              IconButton(
                                icon: Icon(
                                  _obscureWifiPassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 20,
                                ),
                                onPressed: () => setState(
                                  () => _obscureWifiPassword = !_obscureWifiPassword,
                                ),
                              ),
                            IconButton(
                              icon: const Icon(Icons.copy_outlined, size: 18),
                              onPressed: () => _copyText(f.value, f.label),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),

            const SizedBox(height: 16),

            // Category-Specific Actions
            if (ext.category == 'contact' || cm.hasAnyContactData) ...[
              ElevatedButton.icon(
                onPressed: _isSavingContact ? null : _saveAsContact,
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: Text(_isSavingContact ? 'Saving...' : 'Save to Contacts'),
              ),
              const SizedBox(height: 10),
              if (cm.phone.isNotEmpty) ...[
                OutlinedButton.icon(
                  onPressed: () => launchUrl(Uri.parse('tel:${cm.phone}')),
                  icon: const Icon(Icons.call_outlined),
                  label: Text('Call ${cm.phone}'),
                ),
                const SizedBox(height: 8),
              ],
              if (cm.email.isNotEmpty) ...[
                OutlinedButton.icon(
                  onPressed: () => launchUrl(Uri.parse('mailto:${cm.email}')),
                  icon: const Icon(Icons.email_outlined),
                  label: Text('Email ${cm.email}'),
                ),
                const SizedBox(height: 8),
              ],
            ],

            if (ext.category == 'url') ...[
              ElevatedButton.icon(
                onPressed: () => _launchSafeUrl(widget.rawValue),
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Open Website'),
              ),
              const SizedBox(height: 10),
            ],

            if (!_extraction.usedAi) ...[
              OutlinedButton.icon(
                onPressed: _isAnalyzingAi ? null : _analyzeWithGemini,
                icon: _isAnalyzingAi
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome_outlined),
                label: Text(_isAnalyzingAi ? 'Analyzing with Gemini AI...' : 'Analyze with Gemini AI'),
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _copyText(widget.rawValue, 'Raw content'),
                    icon: const Icon(Icons.copy_all_outlined),
                    label: const Text('Copy Raw'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    label: const Text('Scan Another'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _tag(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
