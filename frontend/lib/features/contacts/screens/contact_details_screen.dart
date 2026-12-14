
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/constants/app_icons.dart';
import 'package:frontend/core/services/supabase_storage_service.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/core/utils/card_crop_helper.dart';
import 'package:frontend/features/contacts/models/contact_model.dart';
import 'package:frontend/features/auth/providers/auth_provider.dart';
import 'package:frontend/features/contacts/providers/contact_provider.dart';
import 'package:frontend/features/dashboard/providers/dashboard_provider.dart';
import 'package:frontend/features/contacts/screens/edit_contact_screen.dart';
import 'package:frontend/shared/widgets/app_buttons.dart';

class ContactDetailsScreen extends StatefulWidget {
  final ContactModel contact;

  const ContactDetailsScreen({super.key, required this.contact});

  @override
  State<ContactDetailsScreen> createState() => _ContactDetailsScreenState();
}

class _ContactDetailsScreenState extends State<ContactDetailsScreen> {
  late ContactModel _contact;
  DateTime? _scanDate;

  @override
  void initState() {
    super.initState();
    _contact = widget.contact;
    _scanDate = widget.contact.createdAt;
    _fetchFreshContactDetails();
  }

  Future<void> _fetchFreshContactDetails() async {
    if (_contact.id.isEmpty) return;
    try {
      final row = await SupabaseConfig.client
          .from('contacts')
          .select('*, business_cards(id, original_image, back_image, extracted_text, created_at)')
          .eq('id', _contact.id)
          .maybeSingle();

      if (row != null && mounted) {
        final cardMap = row['business_cards'];
        DateTime? scannedAt;
        if (cardMap is Map) {
          scannedAt = DateTime.tryParse((cardMap['created_at'] ?? '').toString());
        }
        setState(() {
          _contact = ContactModel.fromJson(Map<String, dynamic>.from(row));
          _scanDate = scannedAt ?? _contact.createdAt;
        });
      }
    } catch (e) {
      debugPrint('[Fetch Fresh Contact Soft Failure]: $e');
    }
  }

  Future<void> _handleDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Contact'),
        content: Text('Are you sure you want to delete ${_contact.personName}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final contactProvider = Provider.of<ContactProvider>(context, listen: false);
      final dashProvider = Provider.of<DashboardProvider>(context, listen: false);

      final success = await contactProvider.deleteContact(_contact.id);
      if (context.mounted) {
        if (success) {
          dashProvider.fetchDashboardData();
          Helpers.showSnackBar(context, 'Contact deleted successfully', isSuccess: true);
          Navigator.of(context).pop();
        } else {
          Helpers.showSnackBar(context, 'Failed to delete contact', isError: true);
        }
      }
    }
  }

  Future<void> _handleShareVcf(BuildContext context) async {
    final lines = <String>[
      if (_contact.personName.trim().isNotEmpty) 'Name: ${_contact.personName.trim()}',
      if (_contact.designation.trim().isNotEmpty) 'Title: ${_contact.designation.trim()}',
      if (_contact.companyName.trim().isNotEmpty) 'Company: ${_contact.companyName.trim()}',
      if (_contact.phone.trim().isNotEmpty) 'Phone: ${_contact.phone.trim()}',
      if (_contact.email.trim().isNotEmpty) 'Email: ${_contact.email.trim()}',
      if (_contact.website.trim().isNotEmpty) 'Website: ${_contact.website.trim()}',
      if (_contact.address.trim().isNotEmpty) 'Address: ${_contact.address.trim()}',
    ];
    final text = lines.join('\n');
    await Share.share(text, subject: '${_contact.personName} Contact Card');
  }

  Future<void> _pickAndUploadCardPhoto(BuildContext context) async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 14),
              const Text('Attach Card Photo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), shape: BoxShape.circle),
                  child: const Icon(AppIcons.camera, color: AppColors.primary, size: 20),
                ),
                title: const Text('Take Photo with Camera', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppColors.accent.withValues(alpha: 0.1), shape: BoxShape.circle),
                  child: const Icon(AppIcons.gallery, color: AppColors.accent, size: 20),
                ),
                title: const Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;

    try {
      final picked = await picker.pickImage(source: source, imageQuality: 92);
      if (picked == null) return;

      if (!mounted) return;
      Helpers.showSnackBar(context, 'Cropping card and uploading to Supabase Storage...', isSuccess: true);

      final rawFile = File(picked.path);
      final file = await CardCropHelper.autoCropToCard(rawFile);

      String newImageUrl = '';
      String? cardId;
      final uploaded = await SupabaseStorageService.uploadBusinessCard(frontFile: file);
      if (uploaded != null) {
        newImageUrl = uploaded.imageUrl;
        cardId = uploaded.cardId;
      }

      final finalUrl = newImageUrl.isNotEmpty ? newImageUrl : file.path;
      if (!mounted) return;

      // Update contact on Supabase
      final contactProvider = Provider.of<ContactProvider>(context, listen: false);
      final updatedContact = _contact.copyWith(
        cardImageUrl: finalUrl,
        businessCardId: cardId ?? _contact.businessCardId,
      );

      final success = await contactProvider.updateContact(updatedContact);
      if (success && mounted) {
        setState(() {
          _contact = updatedContact;
        });
        Helpers.showSnackBar(context, 'Card photo attached successfully!', isSuccess: true);
      }
    } catch (e) {
      if (mounted) {
        Helpers.showSnackBar(context, 'Failed to upload photo: $e', isError: true);
      }
    }
  }

  void _showFullImageDialog(String imageUrl, {required String title}) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    title,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
                IconButton(
                  icon: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.close, color: Colors.white, size: 22),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                color: Colors.black,
                child: InteractiveViewer(
                  panEnabled: true,
                  minScale: 0.8,
                  maxScale: 4.0,
                  child: _buildImageWidget(imageUrl, fit: BoxFit.contain),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Pinch to zoom card',
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageWidget(String pathOrUrl, {BoxFit fit = BoxFit.cover}) {
    if (pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://')) {
      return Image.network(
        pathOrUrl,
        fit: fit,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            height: 200,
            color: Colors.grey.shade100,
            child: const Center(
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          return Container(
            height: 160,
            color: Colors.grey.shade100,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(AppIcons.alertCircle, size: 36, color: Colors.grey.shade400),
                  const SizedBox(height: 6),
                  Text(
                    'Card image unavailable',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } else {
      final file = File(pathOrUrl);
      if (file.existsSync()) {
        return Image.file(
          file,
          fit: fit,
          errorBuilder: (_, __, ___) => Container(
            height: 160,
            color: Colors.grey.shade100,
            child: const Center(child: Icon(AppIcons.alertCircle, size: 36)),
          ),
        );
      } else {
        return Container(
          height: 160,
          color: Colors.grey.shade100,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(AppIcons.creditCard, size: 36, color: Colors.grey.shade400),
                const SizedBox(height: 6),
                Text(
                  'Card Photo File Not Found',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        toolbarHeight: 62,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.border),
        ),
        leading: Center(
          child: AppHeaderIconButton(
            icon: AppIcons.back,
            size: 34,
            iconSize: 17,
            tooltip: 'Back',
            onTap: () => Navigator.of(context).pop(),
          ),
        ),
        title: const Text(
          'Contact Details',
          style: TextStyle(
            fontSize: 17.5,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(AppIcons.more, size: 18, color: AppColors.textPrimary),
            onSelected: (val) async {
              if (val == 'edit') {
                final updated = await Navigator.of(context).push<ContactModel>(
                  MaterialPageRoute(builder: (_) => EditContactScreen(contact: _contact)),
                );
                if (updated != null && mounted) {
                  setState(() => _contact = updated);
                }
              } else if (val == 'delete') {
                _handleDelete(context);
              } else if (val == 'vcf') {
                _handleShareVcf(context);
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(AppIcons.edit, size: 17),
                    SizedBox(width: 10),
                    Text('Edit Contact'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'vcf',
                child: Row(
                  children: [
                    Icon(AppIcons.download, size: 17),
                    SizedBox(width: 10),
                    Text('Export as VCF'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(AppIcons.delete, color: AppColors.error, size: 17),
                    SizedBox(width: 10),
                    Text('Delete Contact', style: TextStyle(color: AppColors.error)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 0. Contact Identity Header Card (matches ScanX design system)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppColors.cardShadow,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: AppColors.fabGradient,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        Helpers.getInitials(_contact.personName),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _contact.personName,
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (_contact.designation.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              _contact.designation,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.brandBlue,
                              ),
                            ),
                          ],
                          if (_contact.companyName.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              _contact.companyName,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (_contact.folderName.trim().isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.blueTint,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _contact.folderName.trim(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.brandBlue,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // 1. Card Images (matching Admin Scanned Card Details)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppColors.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Card Images',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD1FAE5),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'Completed',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF065F46),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildTopProfileCardPhoto(context),
                    if (_contact.backImageUrl != null &&
                        _contact.backImageUrl!.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () => _showFullImageDialog(
                          _contact.backImageUrl!,
                          title: '${_contact.personName} - Back Side',
                        ),
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: AspectRatio(
                                aspectRatio: 1.58,
                                child: _buildImageWidget(_contact.backImageUrl!, fit: BoxFit.cover),
                              ),
                            ),
                            Positioned(
                              bottom: 8,
                              right: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.7),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.zoom_in, color: Colors.white, size: 14),
                                    SizedBox(width: 4),
                                    Text(
                                      'Back • Tap to zoom',
                                      style: TextStyle(color: Colors.white, fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (ctx, constraints) {
                        const spacing = 8.0;
                        final tileWidth = (constraints.maxWidth - spacing * 2) / 3;
                        final tiles = <Widget>[
                          if (_contact.phone.isNotEmpty)
                            SizedBox(
                              width: tileWidth,
                              child: AppActionTile(
                                icon: AppIcons.phone,
                                label: 'Call',
                                backgroundColor: AppColors.blueTint,
                                foregroundColor: AppColors.brandBlue,
                                onTap: () => Helpers.launchCall(context, _contact.phone),
                              ),
                            ),
                          if (_contact.email.isNotEmpty)
                            SizedBox(
                              width: tileWidth,
                              child: AppActionTile(
                                icon: AppIcons.email,
                                label: 'Email',
                                backgroundColor: AppColors.purpleTint,
                                foregroundColor: AppColors.purple,
                                onTap: () => Helpers.launchEmail(context, _contact.email),
                              ),
                            ),
                          if (_contact.website.isNotEmpty)
                            SizedBox(
                              width: tileWidth,
                              child: AppActionTile(
                                icon: AppIcons.website,
                                label: 'Website',
                                backgroundColor: AppColors.greenTint,
                                foregroundColor: AppColors.green,
                                onTap: () => Helpers.launchWeb(context, _contact.website),
                              ),
                            ),
                          SizedBox(
                            width: tileWidth,
                            child: AppActionTile(
                              icon: AppIcons.share,
                              label: 'Share',
                              backgroundColor: AppColors.amberTint,
                              foregroundColor: AppColors.amber,
                              onTap: () => _handleShareVcf(context),
                            ),
                          ),
                          SizedBox(
                            width: tileWidth,
                            child: AppActionTile(
                              icon: AppIcons.copy,
                              label: 'Copy',
                              backgroundColor: AppColors.surfaceVariant,
                              foregroundColor: const Color(0xFF374151),
                              onTap: () {
                                final lines = <String>[
                                  if (_contact.personName.trim().isNotEmpty) 'Name: ${_contact.personName.trim()}',
                                  if (_contact.designation.trim().isNotEmpty) 'Title: ${_contact.designation.trim()}',
                                  if (_contact.companyName.trim().isNotEmpty) 'Company: ${_contact.companyName.trim()}',
                                  if (_contact.phone.trim().isNotEmpty) 'Phone: ${_contact.phone.trim()}',
                                  if (_contact.email.trim().isNotEmpty) 'Email: ${_contact.email.trim()}',
                                  if (_contact.website.trim().isNotEmpty) 'Website: ${_contact.website.trim()}',
                                  if (_contact.address.trim().isNotEmpty) 'Address: ${_contact.address.trim()}',
                                ];
                                Clipboard.setData(ClipboardData(text: lines.join('\n')));
                                Helpers.showSnackBar(context, 'Contact details copied to clipboard', isSuccess: true);
                              },
                            ),
                          ),
                        ];
                        return Wrap(
                          spacing: spacing,
                          runSpacing: spacing,
                          children: tiles,
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Scan & Owner Information (matching Admin Scanned Card Details)
              Builder(
                builder: (ctx) {
                  final currentUser = Provider.of<AuthProvider>(ctx, listen: false).user;
                  final scanDateStr = _scanDate != null
                      ? DateFormat('dd MMM yyyy, hh:mm:ss a').format(_scanDate!.toLocal())
                      : 'N/A';
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Scan & Owner Information',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (currentUser != null && currentUser.name.trim().isNotEmpty)
                          _adminStyleInfoRow('Scanned By', currentUser.name.trim()),
                        if (currentUser != null && currentUser.email.trim().isNotEmpty)
                          _adminStyleInfoRow('User Email', currentUser.email.trim()),
                        _adminStyleInfoRow('Scan Date & Time', scanDateStr),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // 3. Extracted Contact Details (matching Admin Scanned Card Details)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppColors.cardShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Extracted Contact Details',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _adminStyleInfoRow('Person Name', _contact.personName),
                    _adminStyleInfoRow('Company Name', _contact.companyName),
                    _adminStyleInfoRow('Designation', _contact.designation),
                    _adminStyleInfoRow(
                      'Phone',
                      _contact.phone,
                      onTap: _contact.phone.isNotEmpty
                          ? () => Helpers.launchCall(context, _contact.phone)
                          : null,
                    ),
                    _adminStyleInfoRow(
                      'Alt Phone',
                      _contact.alternativePhone,
                      onTap: _contact.alternativePhone.isNotEmpty
                          ? () => Helpers.launchCall(context, _contact.alternativePhone)
                          : null,
                    ),
                    _adminStyleInfoRow(
                      'Email',
                      _contact.email,
                      onTap: _contact.email.isNotEmpty
                          ? () => Helpers.launchEmail(context, _contact.email)
                          : null,
                    ),
                    _adminStyleInfoRow(
                      'Website',
                      _contact.website,
                      onTap: _contact.website.isNotEmpty
                          ? () => Helpers.launchWeb(context, _contact.website)
                          : null,
                    ),
                    _adminStyleInfoRow('Address', _contact.address),
                    _adminStyleInfoRow('City', _contact.city),
                    _adminStyleInfoRow('State', _contact.state),
                    _adminStyleInfoRow('Country', _contact.country),
                    _adminStyleInfoRow('GST Number', _contact.gstNumber),
                    _adminStyleInfoRow('Services', _contact.servicesOffered),
                    _adminStyleInfoRow('Notes', _contact.notes),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 4. Bottom Actions: Edit Contact & Delete Contact
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      text: 'Edit Contact',
                      icon: AppIcons.edit,
                      variant: AppButtonVariant.outlined,
                      height: 46,
                      onPressed: () async {
                        final updated = await Navigator.of(context).push<ContactModel>(
                          MaterialPageRoute(
                            builder: (_) => EditContactScreen(contact: _contact),
                          ),
                        );
                        if (updated != null && mounted) {
                          setState(() => _contact = updated);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton(
                      text: 'Delete Contact',
                      icon: AppIcons.delete,
                      variant: AppButtonVariant.dangerOutlined,
                      height: 46,
                      onPressed: () => _handleDelete(context),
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

  Widget _buildTopProfileCardPhoto(BuildContext context) {
    final hasPhoto = _contact.cardImageUrl != null && _contact.cardImageUrl!.trim().isNotEmpty;

    if (hasPhoto) {
      return GestureDetector(
        onTap: () => _showFullImageDialog(
          _contact.cardImageUrl!,
          title: '${_contact.personName} - Business Card',
        ),
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300, width: 1.5),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: AspectRatio(
                  aspectRatio: 1.58,
                  child: _buildImageWidget(_contact.cardImageUrl!, fit: BoxFit.cover),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: Material(
                color: Colors.black.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _pickAndUploadCardPhoto(context),
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(AppIcons.camera, color: Colors.white, size: 16),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.zoom_in, color: Colors.white, size: 14),
                    SizedBox(width: 4),
                    Text(
                      'Tap to zoom',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      return GestureDetector(
        onTap: () => _pickAndUploadCardPhoto(context),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border, width: 1.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(AppIcons.camera, size: 28, color: AppColors.accent),
              ),
              const SizedBox(height: 8),
              const Text(
                'Attach Business Card Photo',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.accent,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Tap to take photo with camera or choose from gallery',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      );
    }
  }

  Widget _adminStyleInfoRow(String label, String value, {VoidCallback? onTap}) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    final content = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: onTap != null ? AppColors.accent : AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: content,
    );
  }
}
