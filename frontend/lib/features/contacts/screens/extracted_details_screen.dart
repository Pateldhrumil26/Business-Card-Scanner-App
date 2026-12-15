import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/constants/app_icons.dart';
import 'package:frontend/core/services/supabase_storage_service.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/contacts/models/contact_model.dart';
import 'package:frontend/features/scanner/models/extraction_result_model.dart';
import 'package:frontend/features/contacts/providers/contact_provider.dart';
import 'package:frontend/features/dashboard/providers/dashboard_provider.dart';
import 'package:frontend/features/scanner/providers/scan_provider.dart';
import 'package:frontend/features/subscription/providers/subscription_provider.dart';
import 'package:frontend/shared/widgets/app_buttons.dart';
import 'package:frontend/shared/widgets/app_text_field.dart';
import 'package:frontend/features/contacts/screens/contact_details_screen.dart';

class ExtractedDetailsScreen extends StatefulWidget {
  final File? cardImageFile;
  final File? backImageFile;
  final ContactModel initialContact;
  final String rawText;
  final List<String> missingFields;
  final String extractionMethod;
  final String? extractionModel;
  final ExtractionConfidence? confidence;
  final List<String> warnings;

  const ExtractedDetailsScreen({
    super.key,
    this.cardImageFile,
    this.backImageFile,
    required this.initialContact,
    this.rawText = '',
    this.missingFields = const [],
    this.extractionMethod = 'local_parser',
    this.extractionModel,
    this.confidence,
    this.warnings = const [],
  });

  @override
  State<ExtractedDetailsScreen> createState() => _ExtractedDetailsScreenState();
}

class _ExtractedDetailsScreenState extends State<ExtractedDetailsScreen> {
  final _formKey = GlobalKey<FormState>();

  // Core Fields (Company, Person 1, Person 2, Mobile 1, Mobile 2, Email, Address)
  late TextEditingController _companyController;
  late TextEditingController _nameController;
  late TextEditingController _person2NameController;
  late TextEditingController _phoneController;
  late TextEditingController _person2PhoneController;
  late TextEditingController _emailController;
  late TextEditingController _websiteController;
  late TextEditingController _addressController;
  late TextEditingController _folderController;

  bool _isSaving = false;
  bool _isRetryingAi = false;
  bool _showFrontPreview = true;
  late String _extractionMethod;
  String? _extractionModel;
  ExtractionConfidence? _confidence;
  late List<String> _warnings;
  late List<String> _missingFields;

  @override
  void initState() {
    super.initState();
    _extractionMethod = widget.extractionMethod;
    _extractionModel = widget.extractionModel;
    _confidence = widget.confidence;
    _warnings = List<String>.from(widget.warnings);
    _missingFields = List<String>.from(widget.missingFields);
    final c = widget.initialContact;

    // Check if multiple persons were detected
    String person1Name = c.personName;
    String person1Phone = c.phone;

    String person2Name = '';
    String person2Phone = c.alternativePhone;

    if (c.detectedPersons.length >= 2) {
      person1Name = c.detectedPersons[0].name;
      person1Phone = c.detectedPersons[0].phone.isNotEmpty ? c.detectedPersons[0].phone : c.phone;

      person2Name = c.detectedPersons[1].name;
      person2Phone = c.detectedPersons[1].phone.isNotEmpty ? c.detectedPersons[1].phone : c.alternativePhone;
    }

    _companyController = TextEditingController(text: c.companyName);
    _nameController = TextEditingController(text: person1Name);
    _person2NameController = TextEditingController(text: person2Name);
    _phoneController = TextEditingController(text: person1Phone);
    _person2PhoneController = TextEditingController(text: person2Phone);
    _emailController = TextEditingController(text: c.email);
    _websiteController = TextEditingController(text: c.website);
    _addressController = TextEditingController(text: c.address);
    final activeFolder = Provider.of<ContactProvider>(context, listen: false).activeFolder;
    _folderController = TextEditingController(
      text: c.folderName.isNotEmpty ? c.folderName : activeFolder,
    );
  }

  @override
  void dispose() {
    _companyController.dispose();
    _nameController.dispose();
    _person2NameController.dispose();
    _phoneController.dispose();
    _person2PhoneController.dispose();
    _emailController.dispose();
    _websiteController.dispose();
    _addressController.dispose();
    _folderController.dispose();
    super.dispose();
  }

  bool _isFieldUncertain(String fieldName) {
    return _missingFields.contains(fieldName);
  }

  Future<void> _handleRetryAi() async {
    if (_isRetryingAi || widget.rawText.trim().isEmpty) return;
    setState(() => _isRetryingAi = true);
    final scanProvider = Provider.of<ScanProvider>(context, listen: false);
    final ok = await scanProvider.retryAiExtraction();
    if (!mounted) return;
    setState(() {
      _isRetryingAi = false;
      if (ok && scanProvider.extractedContact != null) {
        final updated = scanProvider.extractedContact!;
        _extractionMethod = scanProvider.extractionMethod;
        _extractionModel = scanProvider.extractionModel;
        _confidence = scanProvider.confidence;
        _warnings = List<String>.from(scanProvider.warnings);
        _missingFields = List<String>.from(scanProvider.missingFields);
        _companyController.text = updated.companyName;
        _nameController.text = updated.personName;
        _phoneController.text = updated.phone;
        _person2PhoneController.text = updated.alternativePhone;
        _emailController.text = updated.email;
        _websiteController.text = updated.website;
        _addressController.text = updated.address;
      }
    });
  }

  Future<void> _handleSaveContact() async {
    if (!_formKey.currentState!.validate()) {
      Helpers.showSnackBar(context, 'Please fill in required fields', isError: true);
      return;
    }

    setState(() {
      _isSaving = true;
    });

    final contactProvider = Provider.of<ContactProvider>(context, listen: false);
    final dashProvider = Provider.of<DashboardProvider>(context, listen: false);

    final company = _companyController.text.trim();
    final address = _addressController.text.trim();
    final email = _emailController.text.trim().toLowerCase();
    final website = _websiteController.text.trim();
    final notes = widget.initialContact.notes;

    // Check for duplicate mobile number ONLY (per-user) BEFORE uploading/saving
    final duplicate = await contactProvider.findDuplicateContact(
      phone: _phoneController.text.trim(),
      alternativePhone: _person2PhoneController.text.trim(),
    );
    if (duplicate != null) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Contact Already Exists'),
          content: Text(
            'A contact with the same mobile number is already saved in your account:\n\n'
            '${duplicate.personName.isNotEmpty ? duplicate.personName : duplicate.companyName}'
            '${duplicate.phone.isNotEmpty ? '\nPhone: ${duplicate.phone}' : ''}\n\n'
            'Duplicate entry was not stored.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ContactDetailsScreen(contact: duplicate),
                  ),
                );
              },
              child: const Text('View Existing'),
            ),
          ],
        ),
      );
      return;
    }

    // Upload card image(s) to Supabase Storage only when the user confirms Save
    String? businessCardId = widget.initialContact.businessCardId;
    String? cardImageUrl = widget.initialContact.cardImageUrl;
    String? backImageUrl = widget.initialContact.backImageUrl;

    if ((businessCardId == null || businessCardId.isEmpty) &&
        widget.cardImageFile != null &&
        await widget.cardImageFile!.exists()) {
      try {
        final uploaded = await SupabaseStorageService.uploadBusinessCard(
          frontFile: widget.cardImageFile!,
          backFile: widget.backImageFile,
          extractedText: widget.rawText,
          extractionMethod: _extractionMethod,
          extractionModel: _extractionModel,
          extractionConfidence: _confidence?.overall,
        );
        if (uploaded != null) {
          businessCardId = uploaded.cardId;
          cardImageUrl = uploaded.imageUrl;
          backImageUrl = uploaded.backImageUrl;
        }
      } catch (uploadErr) {
        debugPrint('[Save Contact Upload Soft Failure]: $uploadErr');
      }
    }

    // Primary Contact (preserves parsed city/state/services in the background)
    final primaryContact = ContactModel(
      id: widget.initialContact.id,
      businessCardId: businessCardId,
      cardImageUrl: cardImageUrl,
      backImageUrl: backImageUrl,
      companyName: company,
      personName: _nameController.text.trim(),
      designation: widget.initialContact.designation,
      phone: _phoneController.text.trim(),
      alternativePhone: _person2PhoneController.text.trim(),
      email: email,
      website: website,
      address: address,
      city: widget.initialContact.city,
      state: widget.initialContact.state,
      country: widget.initialContact.country.isNotEmpty ? widget.initialContact.country : 'India',
      servicesOffered: widget.initialContact.servicesOffered,
      gstNumber: widget.initialContact.gstNumber,
      folderName: _folderController.text.trim(),
      notes: notes,
    );

    final successPrimary = await contactProvider.createContact(primaryContact);

    // Save Person 2 if filled
    final person2Name = _person2NameController.text.trim();
    bool successSecondary = true;
    if (person2Name.isNotEmpty) {
      final secondaryContact = ContactModel(
        id: '',
        businessCardId: businessCardId,
        cardImageUrl: cardImageUrl,
        backImageUrl: backImageUrl,
        companyName: company,
        personName: person2Name,
        designation: widget.initialContact.designation,
        phone: _person2PhoneController.text.trim().isNotEmpty
            ? _person2PhoneController.text.trim()
            : _phoneController.text.trim(),
        alternativePhone: _phoneController.text.trim(),
        email: email,
        website: website,
        address: address,
        city: widget.initialContact.city,
        state: widget.initialContact.state,
        country: widget.initialContact.country.isNotEmpty ? widget.initialContact.country : 'India',
        servicesOffered: widget.initialContact.servicesOffered,
        gstNumber: widget.initialContact.gstNumber,
        notes: notes.isNotEmpty ? '$notes (Partner)' : 'Partner with ${_nameController.text.trim()}',
      );
      successSecondary = await contactProvider.createContact(secondaryContact);
    }

    if (!mounted) return;

    setState(() {
      _isSaving = false;
    });

    if (successPrimary && successSecondary) {
      context.read<SubscriptionProvider>().incrementMonthlyScansUsed();
      dashProvider.fetchDashboardData();
      final msg = person2Name.isNotEmpty
          ? 'Both contacts saved successfully!'
          : 'Contact saved successfully!';
      Helpers.showSnackBar(context, msg, isSuccess: true);
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      Helpers.showSnackBar(
        context,
        contactProvider.errorMessage ?? 'Failed to save contact. Please check network.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasBackSide = widget.backImageFile != null ||
        (widget.initialContact.backImageUrl != null && widget.initialContact.backImageUrl!.isNotEmpty);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Review Extracted Details'),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Front / Back Side Toggle (if 2-sided card)
                if (hasBackSide)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ChoiceChip(
                          label: const Text('Front Side'),
                          selected: _showFrontPreview,
                          selectedColor: AppColors.accent,
                          labelStyle: TextStyle(
                            color: _showFrontPreview ? Colors.white : AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (val) {
                            if (val) setState(() => _showFrontPreview = true);
                          },
                        ),
                        const SizedBox(width: 12),
                        ChoiceChip(
                          label: const Text('Back Side'),
                          selected: !_showFrontPreview,
                          selectedColor: AppColors.accent,
                          labelStyle: TextStyle(
                            color: !_showFrontPreview ? Colors.white : AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (val) {
                            if (val) setState(() => _showFrontPreview = false);
                          },
                        ),
                      ],
                    ),
                  ),

                // Card Preview Image (supports both File and Network)
                Container(
                  height: 160,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: Colors.grey.shade100,
                    border: Border.all(color: AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _buildPreviewImage(),
                      if (hasBackSide)
                        Positioned(
                          bottom: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.65),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _showFrontPreview ? 'Front Side' : 'Back Side',
                              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // AI Extraction Status, Confidence & Warnings Banner
                _buildExtractionStatusBanner(),

                // ==========================================
                // 1. COMPANY NAME (Top Field)
                // ==========================================
                CustomTextField(
                  controller: _companyController,
                  label: 'Company Name *',
                  hint: 'Company / Business Name',
                  prefixIcon: Icons.business_outlined,
                  isMissingOrUncertain: _isFieldUncertain('companyName'),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Company name is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),

                // ==========================================
                // 2. PERSON NAME
                // ==========================================
                CustomTextField(
                  controller: _nameController,
                  label: 'Person Name *',
                  hint: 'Contact Person Name',
                  prefixIcon: Icons.person_outlined,
                  isMissingOrUncertain: _isFieldUncertain('personName'),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Person name is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),

                // PERSON 2 NAME (Fixed field, populated when 2 persons are detected)
                CustomTextField(
                  controller: _person2NameController,
                  label: 'Person 2 Name (Optional)',
                  hint: 'Second partner/director if on card',
                  prefixIcon: Icons.person_add_alt_outlined,
                ),
                const SizedBox(height: 12),

                // ==========================================
                // 3. MOBILE NUMBER(S) (Full width for clear, unclipped 10-digit view)
                // ==========================================
                CustomTextField(
                  controller: _phoneController,
                  label: 'Mobile Number *',
                  hint: '+91 98765 43210',
                  prefixIcon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  isMissingOrUncertain: _isFieldUncertain('phone'),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Mobile number is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),

                CustomTextField(
                  controller: _person2PhoneController,
                  label: 'Mobile 2 / Alt Phone (Optional)',
                  hint: '+91 98250 12345',
                  prefixIcon: Icons.phone_android_outlined,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 12),

                // ==========================================
                // 4. EMAIL ID
                // ==========================================
                CustomTextField(
                  controller: _emailController,
                  label: 'Email ID',
                  hint: 'contact@company.com',
                  prefixIcon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  isMissingOrUncertain: _isFieldUncertain('email'),
                ),
                const SizedBox(height: 12),

                // ==========================================
                // 5. WEBSITE
                // ==========================================
                CustomTextField(
                  controller: _websiteController,
                  label: 'Website',
                  hint: 'https://www.company.com',
                  prefixIcon: Icons.language_outlined,
                  keyboardType: TextInputType.url,
                ),
                const SizedBox(height: 12),

                // ==========================================
                // 6. BUSINESS ADDRESS
                // ==========================================
                CustomTextField(
                  controller: _addressController,
                  label: 'Business Address',
                  hint: 'Office No, Building, Area, City, State, PIN',
                  prefixIcon: Icons.location_on_outlined,
                  keyboardType: TextInputType.multiline,
                  minLines: 2,
                  maxLines: null,
                ),

                const SizedBox(height: 14),

                Consumer<ContactProvider>(
                  builder: (context, cp, _) {
                    final folders = cp.allFolderNames;
                    final currentVal = _folderController.text.trim();
                    final dropdownVal =
                        folders.contains(currentVal) ? currentVal : '';
                    return Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: dropdownVal,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Folder / Event (Optional)',
                              prefixIcon: Icon(Icons.folder_outlined),
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: '',
                                child: Text('No Folder'),
                              ),
                              ...folders.map(
                                (f) => DropdownMenuItem(
                                  value: f,
                                  child: Text(f, overflow: TextOverflow.ellipsis),
                                ),
                              ),
                            ],
                            onChanged: (v) {
                              _folderController.text = v ?? '';
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.create_new_folder_outlined),
                          tooltip: 'New Folder',
                          onPressed: () async {
                            final c = TextEditingController();
                            final name = await showDialog<String>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('New Folder'),
                                content: TextField(
                                  controller: c,
                                  autofocus: true,
                                  decoration: const InputDecoration(
                                    hintText: 'e.g. 25/12/2026 Ahmedabad IIM Expo',
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.of(ctx).pop(),
                                    child: const Text('Cancel'),
                                  ),
                                  ElevatedButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(c.text.trim()),
                                    child: const Text('Create'),
                                  ),
                                ],
                              ),
                            );
                            if (name != null && name.isNotEmpty) {
                              await cp.addFolder(name);
                              setState(() => _folderController.text = name);
                            }
                          },
                        ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 24),

                // ==========================================
                // EXACTLY ONE SAVE BUTTON
                // ==========================================
                AppButton(
                  text: 'Save Contact',
                  icon: AppIcons.check,
                  isLoading: _isSaving,
                  onPressed: _handleSaveContact,
                ),
                const SizedBox(height: 12),
                AppButton(
                  text: 'Cancel',
                  variant: AppButtonVariant.outlined,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewImage() {
    final isFront = _showFrontPreview;
    final file = isFront ? widget.cardImageFile : (widget.backImageFile ?? widget.cardImageFile);
    final url = isFront ? widget.initialContact.cardImageUrl : (widget.initialContact.backImageUrl ?? widget.initialContact.cardImageUrl);

    if (file != null && file.existsSync()) {
      return Image.file(
        file,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => _buildFallback(url),
      );
    }
    return _buildFallback(url);
  }

  Widget _buildFallback(String? url) {
    if (url != null && url.isNotEmpty) {
      return Image.network(
        url,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const Center(
          child: Icon(Icons.broken_image, size: 40, color: Colors.grey),
        ),
      );
    }
    return const Center(
      child: Icon(Icons.credit_card, size: 40, color: Colors.grey),
    );
  }

  Widget _buildExtractionStatusBanner() {
    final isGemini = _extractionMethod == 'gemini';
    final confPct = ((_confidence?.overall ?? 0.0) * 100).round();

    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isGemini ? Colors.blue.shade50 : const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isGemini ? Colors.blue.shade100 : const Color(0xFFFDE68A),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isGemini ? Icons.auto_awesome_rounded : Icons.offline_bolt_outlined,
                size: 17,
                color: isGemini ? Colors.blue.shade700 : const Color(0xFFB45309),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isGemini ? 'Details Extracted' : 'Offline Extraction',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isGemini ? Colors.blue.shade900 : const Color(0xFF92400E),
                  ),
                ),
              ),
              if (confPct > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$confPct% conf',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
            ],
          ),
          if (_warnings.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _warnings.join(' • '),
              style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
            ),
          ],
          if (!isGemini && widget.rawText.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 30,
              child: OutlinedButton.icon(
                onPressed: _isRetryingAi ? null : _handleRetryAi,
                icon: _isRetryingAi
                    ? const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh, size: 14),
                label: Text(
                  _isRetryingAi ? 'Retrying...' : 'Retry Extraction',
                  style: const TextStyle(fontSize: 11.5),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
