import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/csv_web_downloader_stub.dart'
    if (dart.library.html) '../../../core/utils/csv_web_downloader_web.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/shared/widgets/app_buttons.dart';
import 'package:frontend/shared/widgets/app_text_field.dart';
import 'package:frontend/features/qr_scanner/providers/qr_generator_provider.dart';
import 'package:frontend/features/qr_scanner/services/qr_generator_service.dart';

class QrGeneratorScreen extends StatefulWidget {
  const QrGeneratorScreen({super.key});

  @override
  State<QrGeneratorScreen> createState() => _QrGeneratorScreenState();
}

class _QrGeneratorScreenState extends State<QrGeneratorScreen> {
  final _formKey = GlobalKey<FormState>();

  String _selectedType = 'contact'; // contact | url | wifi | event_badge | payment_upi | text
  String _linkType = 'public'; // public | one_time
  String _expiryOption = '7d'; // 1h | 24h | 7d | 30d | never
  Color _qrColor = const Color(0xFF0F172A);

  String? _generatedPayload;
  String? _generatedShareUrl;

  // Shared controllers
  final _c1 = TextEditingController();
  final _c2 = TextEditingController();
  final _c3 = TextEditingController();
  final _c4 = TextEditingController();
  final _c5 = TextEditingController();
  final _c6 = TextEditingController();
  final _c7 = TextEditingController();
  String _wifiSecurity = 'WPA';

  static const _types = [
    ('contact', 'Contact'),
    ('url', 'Website'),
    ('wifi', 'Wi-Fi'),
    ('event_badge', 'Event'),
    ('payment_upi', 'UPI'),
    ('text', 'Text'),
  ];

  static const _colors = [
    Color(0xFF0F172A),
    Color(0xFF056BEB),
    Color(0xFF0F766E),
    Color(0xFF7C3AED),
    Color(0xFFB91C1C),
  ];

  @override
  void dispose() {
    _c1.dispose();
    _c2.dispose();
    _c3.dispose();
    _c4.dispose();
    _c5.dispose();
    _c6.dispose();
    _c7.dispose();
    super.dispose();
  }

  void _clearFields() {
    _c1.clear();
    _c2.clear();
    _c3.clear();
    _c4.clear();
    _c5.clear();
    _c6.clear();
    _c7.clear();
    _generatedPayload = null;
    _generatedShareUrl = null;
  }

  String _buildDirectPayload() {
    switch (_selectedType) {
      case 'contact':
        return QrGeneratorService.buildVCardPayload(
          fullName: _c1.text,
          company: _c2.text,
          designation: _c3.text,
          phone: _c4.text,
          email: _c5.text,
          website: _c6.text,
          address: _c7.text,
        );
      case 'url':
        return _c1.text.trim();
      case 'wifi':
        return QrGeneratorService.buildWifiPayload(
          ssid: _c1.text,
          password: _c2.text,
          securityType: _wifiSecurity,
        );
      case 'event_badge':
        return QrGeneratorService.buildEventPayload(
          eventName: _c1.text,
          attendeeName: _c2.text,
          organization: _c3.text,
          eventDate: _c4.text,
          ticketId: _c5.text,
        );
      case 'payment_upi':
        return QrGeneratorService.buildUpiPayload(
          upiId: _c1.text,
          merchantName: _c2.text,
          amount: _c3.text,
        );
      default:
        return _c3.text.trim().isNotEmpty ? _c3.text.trim() : _c1.text.trim();
    }
  }

  Map<String, dynamic> _buildSharedDataMap() {
    switch (_selectedType) {
      case 'contact':
        return {
          'full_name': _c1.text.trim(),
          'company': _c2.text.trim(),
          'designation': _c3.text.trim(),
          'phone': _c4.text.trim(),
          'email': _c5.text.trim(),
          'website': _c6.text.trim(),
          'address': _c7.text.trim(),
        };
      case 'url':
        return {'url': _c1.text.trim(), 'title': _c2.text.trim()};
      case 'wifi':
        return {
          'ssid': _c1.text.trim(),
          'password': _c2.text.trim(),
          'security': _wifiSecurity,
        };
      case 'event_badge':
        return {
          'event_name': _c1.text.trim(),
          'attendee_name': _c2.text.trim(),
          'organization': _c3.text.trim(),
          'event_date': _c4.text.trim(),
          'ticket_id': _c5.text.trim(),
        };
      case 'payment_upi':
        return {
          'upi_id': _c1.text.trim(),
          'merchant_name': _c2.text.trim(),
          'amount': _c3.text.trim(),
        };
      default:
        return {
          'title': _c1.text.trim(),
          'description': _c2.text.trim(),
          'text': _c3.text.trim(),
        };
    }
  }

  Future<void> _generateQr() async {
    if (!_formKey.currentState!.validate()) return;

    final directPayload = _buildDirectPayload();
    final provider = Provider.of<QrGeneratorProvider>(context, listen: false);
    final title = _c1.text.trim().isNotEmpty ? _c1.text.trim() : 'ScanX Shared QR';

    final share = await provider.createShareLink(
      category: _selectedType,
      title: title,
      sharedData: _buildSharedDataMap(),
      linkType: _linkType,
      expiryOption: _expiryOption,
    );

    if (!mounted) return;
    if (share != null && (share.shareUrl ?? '').isNotEmpty) {
      setState(() {
        _generatedShareUrl = share.shareUrl;
        _generatedPayload = share.shareUrl;
      });
      Helpers.showSnackBar(context, 'QR Code & Shareable Link ready!', isSuccess: true);
    } else {
      // Graceful fallback to direct QR payload if share Edge Function is not deployed yet
      setState(() {
        _generatedShareUrl = null;
        _generatedPayload = directPayload;
      });
      Helpers.showSnackBar(
        context,
        provider.errorMessage ?? 'QR Code generated (share link unavailable).',
        isError: true,
      );
    }
  }

  Future<void> _openShareSheet(String url, String title) async {
    final encodedUrl = Uri.encodeComponent(url);
    final encodedText = Uri.encodeComponent('$title — $url');

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Share Link',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _shareChip(
                    ctx,
                    icon: Icons.chat_outlined,
                    label: 'WhatsApp',
                    onTap: () => launchUrl(
                      Uri.parse('https://wa.me/?text=$encodedText'),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  _shareChip(
                    ctx,
                    icon: Icons.work_outline,
                    label: 'LinkedIn',
                    onTap: () => launchUrl(
                      Uri.parse('https://www.linkedin.com/sharing/share-offsite/?url=$encodedUrl'),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  _shareChip(
                    ctx,
                    icon: Icons.facebook_outlined,
                    label: 'Facebook',
                    onTap: () => launchUrl(
                      Uri.parse('https://www.facebook.com/sharer/sharer.php?u=$encodedUrl'),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  _shareChip(
                    ctx,
                    icon: Icons.send_outlined,
                    label: 'Telegram',
                    onTap: () => launchUrl(
                      Uri.parse('https://t.me/share/url?url=$encodedUrl&text=${Uri.encodeComponent(title)}'),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  _shareChip(
                    ctx,
                    icon: Icons.email_outlined,
                    label: 'Email',
                    onTap: () => launchUrl(
                      Uri.parse('mailto:?subject=${Uri.encodeComponent(title)}&body=$encodedText'),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  _shareChip(
                    ctx,
                    icon: Icons.share_outlined,
                    label: 'More',
                    onTap: () => Share.share('$title\n$url'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _shareChip(
    BuildContext ctx, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return ActionChip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      onPressed: () {
        Navigator.of(ctx).pop();
        onTap();
      },
    );
  }

  Future<void> _downloadQr() async {
    if (_generatedPayload == null) return;
    try {
      final bytes = await QrGeneratorService.renderQrToPngBytes(
        data: _generatedPayload!,
        foreground: _qrColor,
      );
      final fileName = 'scanx_qr_${DateTime.now().millisecondsSinceEpoch}.png';

      if (kIsWeb) {
        await downloadFileOnWeb(bytes, fileName, mimeType: 'image/png');
        if (mounted) {
          Helpers.showSnackBar(context, 'QR image downloaded!', isSuccess: true);
        }
        return;
      }

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes);
      await Share.shareXFiles([XFile(file.path)], text: 'ScanX QR Code');
    } catch (e) {
      if (mounted) {
        Helpers.showSnackBar(context, 'Export failed: $e', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCreating = context.watch<QrGeneratorProvider>().isCreating;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Create QR Code')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Type Selector
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _types.map((t) {
                  final (key, label) = t;
                  return ChoiceChip(
                    label: Text(label),
                    selected: _selectedType == key,
                    onSelected: (_) => setState(() {
                      _selectedType = key;
                      _clearFields();
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // Link Access & Expiry
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Share Link Access & Expiry',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _linkType,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Access Mode',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: const [
                              DropdownMenuItem(value: 'public', child: Text('Public Link')),
                              DropdownMenuItem(value: 'one_time', child: Text('One-Time Link')),
                            ],
                            onChanged: (v) => setState(() => _linkType = v ?? 'public'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _expiryOption,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Expiry',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: const [
                              DropdownMenuItem(value: '1h', child: Text('1 Hour')),
                              DropdownMenuItem(value: '24h', child: Text('24 Hours')),
                              DropdownMenuItem(value: '7d', child: Text('7 Days')),
                              DropdownMenuItem(value: '30d', child: Text('30 Days')),
                              DropdownMenuItem(value: 'never', child: Text('Never')),
                            ],
                            onChanged: (v) => setState(() => _expiryOption = v ?? '7d'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Dynamic Form
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: _buildDynamicFields(),
                ),
              ),

              const SizedBox(height: 14),
              // Color Picker
              Row(
                children: [
                  const Text('QR Color:', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(width: 12),
                  ..._colors.map(
                    (c) => GestureDetector(
                      onTap: () => setState(() => _qrColor = c),
                      child: Container(
                        margin: const EdgeInsets.only(right: 10),
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _qrColor == c ? AppColors.brandBlue : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              AppButton(
                text: 'Generate QR Code',
                isLoading: isCreating,
                onPressed: _generateQr,
              ),

              if (_generatedPayload != null) ...[
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      QrImageView(
                        data: _generatedPayload!,
                        version: QrVersions.auto,
                        size: 210,
                        errorCorrectionLevel: QrErrorCorrectLevel.H,
                        eyeStyle: QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: _qrColor,
                        ),
                        dataModuleStyle: QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: _qrColor,
                        ),
                      ),
                      if (_generatedShareUrl != null) ...[
                        const SizedBox(height: 12),
                        SelectableText(
                          _generatedShareUrl!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.brandBlue,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                if (_generatedShareUrl == null) {
                                  Helpers.showSnackBar(
                                    context,
                                    'Deploy create-qr-share in Supabase to generate a shareable URL.',
                                    isError: true,
                                  );
                                  return;
                                }
                                Clipboard.setData(ClipboardData(text: _generatedShareUrl!));
                                Helpers.showSnackBar(
                                  context,
                                  'Share URL copied to clipboard!',
                                  isSuccess: true,
                                );
                              },
                              icon: const Icon(Icons.copy, size: 16),
                              label: const Text('Copy Link'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                if (_generatedShareUrl == null) {
                                  Helpers.showSnackBar(
                                    context,
                                    'Deploy create-qr-share in Supabase to share a public URL.',
                                    isError: true,
                                  );
                                  return;
                                }
                                _openShareSheet(
                                  _generatedShareUrl!,
                                  _c1.text.trim().isNotEmpty ? _c1.text.trim() : 'ScanX Shared Details',
                                );
                              },
                              icon: const Icon(Icons.share_outlined, size: 16),
                              label: const Text('Share Link'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton.icon(
                          onPressed: _downloadQr,
                          icon: const Icon(Icons.download_outlined, size: 16),
                          label: const Text('Download / Share QR Image'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      ),
    );
  }

  List<Widget> _buildDynamicFields() {
    switch (_selectedType) {
      case 'contact':
        return [
          CustomTextField(
            controller: _c1,
            label: 'Full Name',
            isRequired: true,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
          ),
          const SizedBox(height: 12),
          CustomTextField(controller: _c2, label: 'Company'),
          const SizedBox(height: 12),
          CustomTextField(controller: _c3, label: 'Designation'),
          const SizedBox(height: 12),
          CustomTextField(
            controller: _c4,
            label: 'Phone',
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 12),
          CustomTextField(
            controller: _c5,
            label: 'Email',
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 12),
          CustomTextField(controller: _c6, label: 'Website', keyboardType: TextInputType.url),
          const SizedBox(height: 12),
          CustomTextField(controller: _c7, label: 'Address', maxLines: 2),
        ];
      case 'url':
        return [
          CustomTextField(
            controller: _c1,
            label: 'Website URL',
            hint: 'https://example.com',
            keyboardType: TextInputType.url,
            isRequired: true,
            validator: (v) {
              final uri = Uri.tryParse((v ?? '').trim());
              if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
                return 'Enter a valid http/https URL';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          CustomTextField(controller: _c2, label: 'Optional Title'),
        ];
      case 'wifi':
        return [
          CustomTextField(
            controller: _c1,
            label: 'Network Name (SSID)',
            isRequired: true,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
          ),
          const SizedBox(height: 12),
          CustomTextField(controller: _c2, label: 'Password', obscureText: true),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _wifiSecurity,
            decoration: const InputDecoration(
              labelText: 'Security Type',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'WPA', child: Text('WPA / WPA2')),
              DropdownMenuItem(value: 'WEP', child: Text('WEP')),
              DropdownMenuItem(value: 'nopass', child: Text('Open (No Password)')),
            ],
            onChanged: (v) => setState(() => _wifiSecurity = v ?? 'WPA'),
          ),
        ];
      case 'event_badge':
        return [
          CustomTextField(
            controller: _c1,
            label: 'Event Name',
            isRequired: true,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
          ),
          const SizedBox(height: 12),
          CustomTextField(controller: _c2, label: 'Attendee Name'),
          const SizedBox(height: 12),
          CustomTextField(controller: _c3, label: 'Organization / Location'),
          const SizedBox(height: 12),
          CustomTextField(controller: _c4, label: 'Event Date (e.g. 2026-12-20)'),
          const SizedBox(height: 12),
          CustomTextField(controller: _c5, label: 'Ticket / Reference ID'),
        ];
      case 'payment_upi':
        return [
          CustomTextField(
            controller: _c1,
            label: 'UPI ID',
            hint: 'merchant@upi',
            isRequired: true,
            validator: (v) =>
                (v == null || !v.contains('@')) ? 'Enter a valid UPI ID' : null,
          ),
          const SizedBox(height: 12),
          CustomTextField(
            controller: _c2,
            label: 'Merchant Name',
            isRequired: true,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
          ),
          const SizedBox(height: 12),
          CustomTextField(
            controller: _c3,
            label: 'Optional Amount (INR)',
            keyboardType: TextInputType.number,
          ),
        ];
      default:
        return [
          CustomTextField(
            controller: _c1,
            label: 'Title',
            isRequired: true,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
          ),
          const SizedBox(height: 12),
          CustomTextField(controller: _c2, label: 'Description'),
          const SizedBox(height: 12),
          CustomTextField(
            controller: _c3,
            label: 'Custom Text',
            maxLines: 4,
            isRequired: true,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
          ),
        ];
    }
  }
}
