import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/constants/app_icons.dart';
import 'package:frontend/core/utils/csv_export_helper.dart';
import 'package:frontend/core/utils/document_scanner_helper.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/contacts/models/contact_model.dart';
import 'package:frontend/features/contacts/providers/contact_provider.dart';
import 'package:frontend/features/contacts/screens/contact_details_screen.dart';
import 'package:frontend/features/contacts/widgets/contact_card.dart';
import 'package:frontend/features/contacts/widgets/contact_quick_detail_sheet.dart';
import 'package:frontend/features/scanner/screens/ocr_processing_screen.dart';
import 'package:frontend/features/subscription/providers/subscription_provider.dart';
import 'package:frontend/shared/animations/pressable_scale.dart';
import 'package:frontend/shared/widgets/app_buttons.dart';
import 'package:frontend/shared/widgets/app_skeleton.dart';
import 'package:frontend/shared/widgets/empty_state.dart';
import 'package:frontend/shared/widgets/feature_lock_dialog.dart';

class ContactListScreen extends StatefulWidget {
  const ContactListScreen({super.key});

  @override
  State<ContactListScreen> createState() => _ContactListScreenState();
}

class _ContactListScreenState extends State<ContactListScreen> {
  final _searchController = TextEditingController();
  bool _isExporting = false;
  bool _isDeletingSelected = false;
  String? _selectedFolder; // null = root view, '__ALL__' = all cards, else folder name
  String _contactFilter = 'all'; // 'all' | 'folders' | 'recent'
  final Set<String> _selectedIds = {};

  bool get _isSelectionMode => _selectedIds.isNotEmpty;

  void _toggleSelection(String contactId) {
    setState(() {
      if (_selectedIds.contains(contactId)) {
        _selectedIds.remove(contactId);
      } else {
        _selectedIds.add(contactId);
      }
    });
  }

  void _clearSelection() {
    if (_selectedIds.isNotEmpty) {
      setState(() => _selectedIds.clear());
    }
  }

  Future<void> _deleteSelectedContacts(ContactProvider contactProvider) async {
    if (_selectedIds.isEmpty || _isDeletingSelected) return;
    final count = _selectedIds.length;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Contacts'),
        content: Text(
          count == 1
              ? 'Are you sure you want to delete this selected contact?'
              : 'Are you sure you want to delete $count selected contacts?',
        ),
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
    if (confirm != true || !mounted) return;

    setState(() => _isDeletingSelected = true);
    final ids = _selectedIds.toList();
    final deletedCount = await contactProvider.deleteContacts(ids);
    if (!mounted) return;
    setState(() {
      _isDeletingSelected = false;
      _selectedIds.clear();
    });

    if (deletedCount > 0) {
      Helpers.showSnackBar(
        context,
        deletedCount == 1
            ? '1 contact deleted'
            : '$deletedCount contacts deleted',
        isSuccess: true,
      );
    } else {
      Helpers.showSnackBar(
        context,
        contactProvider.errorMessage ?? 'Failed to delete selected contacts',
        isError: true,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<ContactProvider>(context, listen: false);
      _searchController.text = provider.searchQuery;
      provider.loadFolders();
      provider.fetchContacts();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String val) {
    setState(() {});
    Provider.of<ContactProvider>(context, listen: false).searchContacts(val);
  }

  Future<void> _showCreateFolderDialog() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'New Contact Folder',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Organize scanned business cards by event or team.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'e.g., Ahmedabad Tech Expo 2026',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Create Folder'),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty && mounted) {
      await Provider.of<ContactProvider>(context, listen: false).addFolder(name);
      setState(() => _selectedFolder = name);
      if (mounted) {
        Helpers.showSnackBar(context, 'Folder "$name" created', isSuccess: true);
      }
    }
  }

  Future<void> _confirmDeleteFolder(String folderName) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Folder?'),
        content: Text(
          'Remove folder "$folderName"? Your saved contacts will remain in All.',
        ),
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
    if (ok == true && mounted) {
      await Provider.of<ContactProvider>(context, listen: false)
          .deleteFolder(folderName);
      if (_selectedFolder == folderName) {
        setState(() => _selectedFolder = null);
      }
      if (mounted) {
        Helpers.showSnackBar(
          context,
          'Folder "$folderName" removed',
          isSuccess: true,
        );
      }
    }
  }

  Future<void> _exportCsv() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final provider = Provider.of<ContactProvider>(context, listen: false);
      final allContacts = await provider.fetchAllContactsForExport();
      if (!mounted) return;
      final contactsToExport =
          (_selectedFolder != null && _selectedFolder != '__ALL__')
              ? allContacts
                  .where((c) => c.folderName.trim() == _selectedFolder)
                  .toList()
              : allContacts;
      if (contactsToExport.isEmpty) {
        Helpers.showSnackBar(context, 'No contacts to export', isWarning: true);
        return;
      }
      final msg = await CsvExportHelper.exportContactsToCsv(contactsToExport);
      if (mounted) {
        Helpers.showSnackBar(context, msg, isSuccess: true);
      }
    } catch (e) {
      if (mounted) {
        Helpers.showSnackBar(context, 'Export failed: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contactProvider = Provider.of<ContactProvider>(context);
    final subProvider = Provider.of<SubscriptionProvider>(context);
    final excelUnlocked = subProvider.hasFeature(
      SubscriptionProvider.featureExcelExport,
    );

    return PopScope(
      canPop: !_isSelectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isSelectionMode) {
          _clearSelection();
        }
      },
      child: Scaffold(
      backgroundColor: AppColors.background,
      appBar: _isSelectionMode
          ? AppBar(
              backgroundColor: AppColors.surface,
              elevation: 0,
              toolbarHeight: 66,
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Container(height: 1, color: AppColors.border),
              ),
              leading: IconButton(
                icon: const Icon(AppIcons.close, color: AppColors.textPrimary),
                tooltip: 'Cancel selection',
                onPressed: _clearSelection,
              ),
              title: Text(
                '${_selectedIds.length} selected',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              actions: [
                Center(
                  child: AppPillButton(
                    icon: LucideIcons.checkCheck,
                    label: _selectedIds.length == contactProvider.contacts.length
                        ? 'Clear'
                        : 'Select All',
                    onTap: () {
                      setState(() {
                        if (_selectedIds.length ==
                            contactProvider.contacts.length) {
                          _selectedIds.clear();
                        } else {
                          _selectedIds
                            ..clear()
                            ..addAll(contactProvider.contacts.map((c) => c.id));
                        }
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Center(
                  child: AppPillButton(
                    icon: LucideIcons.trash2,
                    label: 'Delete',
                    isLoading: _isDeletingSelected,
                    backgroundColor: const Color(0xFFFEE2E2),
                    foregroundColor: AppColors.error,
                    onTap: () => _deleteSelectedContacts(contactProvider),
                  ),
                ),
                const SizedBox(width: 12),
              ],
            )
          : AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        toolbarHeight: 66,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.border),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Contacts',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${contactProvider.contacts.length} business cards digitized',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          Center(
            child: AppPillButton(
              icon: AppIcons.folderPlus,
              label: 'Folder',
              onTap: _showCreateFolderDialog,
            ),
          ),
          const SizedBox(width: 6),
          Center(
            child: AppPillButton(
              icon: excelUnlocked ? AppIcons.download : LucideIcons.lock,
              label: '.xlsx',
              isLoading: _isExporting,
              backgroundColor:
                  excelUnlocked ? AppColors.blueTint : AppColors.amberTint,
              foregroundColor:
                  excelUnlocked ? AppColors.accent : AppColors.amber,
              onTap: () {
                if (!excelUnlocked) {
                  FeatureLockDialog.show(
                    context,
                    featureKey: SubscriptionProvider.featureExcelExport,
                    featureName: 'Advanced Excel Export',
                    description:
                        'Export formatted .xlsx spreadsheets for Contacts CRM.',
                  );
                  return;
                }
                _exportCsv();
              },
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(
              AppIcons.sort,
              size: 18,
              color: AppColors.textPrimary,
            ),
            tooltip: 'Sort By',
            initialValue: contactProvider.sortBy,
            onSelected: contactProvider.setSortBy,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'newest', child: Text('Newest First')),
              PopupMenuItem(value: 'oldest', child: Text('Oldest First')),
              PopupMenuItem(value: 'name-asc', child: Text('Name (A-Z)')),
              PopupMenuItem(value: 'company-asc', child: Text('Company (A-Z)')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Rounded-16 White Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: AppColors.cardShadow,
              ),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Search by name, company, email, phone...',
                  prefixIcon: const Icon(
                    AppIcons.search,
                    size: 17,
                    color: AppColors.textMuted,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            AppIcons.close,
                            size: 16,
                            color: AppColors.textMuted,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            _onSearchChanged('');
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                ),
              ),
            ),
          ),

          // Contact List / Folders Grid / Empty State
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => contactProvider.fetchContacts(refresh: true),
              color: AppColors.brandBlue,
              child: contactProvider.isLoading && contactProvider.contacts.isEmpty
                  ? const AppContactListSkeleton()
                  : contactProvider.contacts.isEmpty &&
                          contactProvider.allFolderNames.isEmpty
                      ? EmptyState(
                          icon: AppIcons.contacts,
                          title: 'No Contacts Found',
                          subtitle: contactProvider.searchQuery.isNotEmpty
                              ? 'No results matching "${contactProvider.searchQuery}".'
                              : 'You haven\'t saved any business card contacts yet.',
                          buttonText: 'Scan Business Card',
                          onButtonPressed: () async {
                            try {
                              final images = await DocumentScannerHelper.scanCards(
                                isBatch: false,
                                pageLimit: 2,
                              );
                              if (images.isNotEmpty && context.mounted) {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => OcrProcessingScreen(
                                      cardImageFile: images.first,
                                      backImageFile:
                                          images.length > 1 ? images[1] : null,
                                    ),
                                  ),
                                );
                              }
                            } catch (e) {
                              final isCancelled =
                                  e.toString().toLowerCase().contains('cancel');
                              if (context.mounted && !isCancelled) {
                                Helpers.showSnackBar(
                                  context,
                                  'Card scanning is supported on Android & iOS devices.',
                                  isError: true,
                                );
                              }
                            }
                          },
                        )
                      : Builder(
                          builder: (context) {
                            final allCardContacts = contactProvider.contacts
                                .where((c) =>
                                    (c.businessCardId ?? '').isNotEmpty ||
                                    (c.cardImageUrl ?? '').isNotEmpty)
                                .toList();

                            final query =
                                _searchController.text.trim().toLowerCase();
                            final folders = query.isEmpty
                                ? contactProvider.allFolderNames
                                : contactProvider.allFolderNames
                                    .where((f) => f.toLowerCase().contains(query))
                                    .toList();

                            // Inside a selected folder
                            if (_selectedFolder != null) {
                              final isAll = _selectedFolder == '__ALL__';
                              final folderContacts = (isAll
                                      ? allCardContacts
                                      : allCardContacts
                                          .where((c) =>
                                              c.folderName.trim() ==
                                              _selectedFolder)
                                          .toList())
                                  .where((c) {
                                if (query.isEmpty) return true;
                                return c.personName
                                        .toLowerCase()
                                        .contains(query) ||
                                    c.companyName.toLowerCase().contains(query) ||
                                    c.phone.toLowerCase().contains(query) ||
                                    c.email.toLowerCase().contains(query);
                              }).toList();

                              final headerTitle =
                                  isAll ? 'All Cards' : _selectedFolder!;
                              return Column(
                                children: [
                                  Padding(
                                    padding:
                                        const EdgeInsets.fromLTRB(16, 8, 16, 4),
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: AppColors.surface,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(color: AppColors.border),
                                        boxShadow: AppColors.cardShadow,
                                      ),
                                      child: Row(
                                        children: [
                                          Material(
                                            color: AppColors.surfaceVariant,
                                            borderRadius:
                                                BorderRadius.circular(11),
                                            child: InkWell(
                                              onTap: () => setState(
                                                  () => _selectedFolder = null),
                                              borderRadius:
                                                  BorderRadius.circular(11),
                                              child: const SizedBox(
                                                width: 34,
                                                height: 34,
                                                child: Icon(
                                                  AppIcons.back,
                                                  size: 16,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          const Icon(
                                            AppIcons.folder,
                                            color: AppColors.brandBlue,
                                            size: 18,
                                          ),
                                          const SizedBox(width: 7),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  headerTitle,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14,
                                                    color: AppColors.textPrimary,
                                                  ),
                                                ),
                                                Text(
                                                  '${folderContacts.length} business card(s)',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color:
                                                        AppColors.textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                              AppIcons.scan,
                                              color: AppColors.brandBlue,
                                              size: 18,
                                            ),
                                            tooltip:
                                                'Scan Card into $headerTitle',
                                            onPressed: () async {
                                              contactProvider.setActiveFolder(
                                                isAll ? '' : _selectedFolder!,
                                              );
                                              try {
                                                final images =
                                                    await DocumentScannerHelper
                                                        .scanCards(
                                                  isBatch: false,
                                                  pageLimit: 2,
                                                );
                                                if (images.isNotEmpty &&
                                                    context.mounted) {
                                                  Navigator.of(context).push(
                                                    MaterialPageRoute(
                                                      builder: (_) =>
                                                          OcrProcessingScreen(
                                                        cardImageFile:
                                                            images.first,
                                                        backImageFile:
                                                            images.length > 1
                                                                ? images[1]
                                                                : null,
                                                      ),
                                                    ),
                                                  );
                                                }
                                              } catch (e) {
                                                final cancelled = e
                                                    .toString()
                                                    .toLowerCase()
                                                    .contains('cancel');
                                                if (context.mounted &&
                                                    !cancelled) {
                                                  final msg = e
                                                          .toString()
                                                          .contains(
                                                              'MissingPluginException')
                                                      ? 'Card scanning is only supported on Android & iOS mobile devices.'
                                                      : 'Unable to open scanner. Please try again.';
                                                  Helpers.showSnackBar(
                                                    context,
                                                    msg,
                                                    isError: true,
                                                  );
                                                }
                                              }
                                            },
                                          ),
                                          if (!isAll)
                                            IconButton(
                                              icon: const Icon(
                                                AppIcons.delete,
                                                color: AppColors.error,
                                                size: 17,
                                              ),
                                              tooltip: 'Delete Folder',
                                              onPressed: () =>
                                                  _confirmDeleteFolder(
                                                      _selectedFolder!),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: folderContacts.isEmpty
                                        ? const Center(
                                            child: Text(
                                              'No cards in this folder yet.',
                                              style: TextStyle(
                                                color: AppColors.textSecondary,
                                                fontSize: 13,
                                              ),
                                            ),
                                          )
                                        : NotificationListener<ScrollNotification>(
                                            onNotification: (notification) {
                                              if (notification.metrics.pixels >=
                                                      notification.metrics
                                                              .maxScrollExtent -
                                                          200 &&
                                                  contactProvider
                                                      .hasMoreContacts &&
                                                  !contactProvider.isLoading) {
                                                contactProvider
                                                    .loadMoreContacts();
                                              }
                                              return false;
                                            },
                                            child: ListView.builder(
                                            padding: const EdgeInsets.all(16),
                                            itemCount: folderContacts.length,
                                            itemBuilder: (_, index) {
                                              final ContactModel contact =
                                                  folderContacts[index];
                                              return ContactCard(
                                                contact: contact,
                                                showViewButton:
                                                    !_isSelectionMode,
                                                isSelected: _selectedIds
                                                    .contains(contact.id),
                                                onLongPress: () =>
                                                    _toggleSelection(contact.id),
                                                onViewDetails: () {
                                                  Navigator.of(context).push(
                                                    MaterialPageRoute(
                                                      builder: (_) =>
                                                          ContactDetailsScreen(
                                                        contact: contact,
                                                      ),
                                                    ),
                                                  );
                                                },
                                                onTap: () {
                                                  if (_isSelectionMode) {
                                                    _toggleSelection(contact.id);
                                                  } else {
                                                    showContactQuickDetailSheet(
                                                      context,
                                                      contact,
                                                    );
                                                  }
                                                },
                                              );
                                            },
                                          ),
                                          ),
                                  ),
                                ],
                              );
                            }

                            // Root View: Filter Chips + 2-Column Folders Grid + Business Cards List
                            final filteredContacts = query.isEmpty
                                ? allCardContacts
                                : allCardContacts.where((c) {
                                    return c.personName
                                            .toLowerCase()
                                            .contains(query) ||
                                        c.companyName
                                            .toLowerCase()
                                            .contains(query) ||
                                        c.phone.toLowerCase().contains(query) ||
                                        c.email.toLowerCase().contains(query);
                                  }).toList();
                            final displayContacts = _contactFilter == 'recent'
                                ? filteredContacts.take(5).toList()
                                : filteredContacts;

                            return ListView(
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                              children: [
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      AppFilterChip(
                                        label: 'All (${allCardContacts.length})',
                                        selected: _contactFilter == 'all',
                                        onTap: () => setState(
                                            () => _contactFilter = 'all'),
                                      ),
                                      const SizedBox(width: 8),
                                      AppFilterChip(
                                        label:
                                            'Folders (${contactProvider.allFolderNames.length})',
                                        selected: _contactFilter == 'folders',
                                        onTap: () => setState(
                                            () => _contactFilter = 'folders'),
                                      ),
                                      const SizedBox(width: 8),
                                      AppFilterChip(
                                        label: 'Recent',
                                        selected: _contactFilter == 'recent',
                                        onTap: () => setState(
                                            () => _contactFilter = 'recent'),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                if ((_contactFilter == 'all' ||
                                        _contactFilter == 'folders') &&
                                    folders.isNotEmpty) ...[
                                  const Text(
                                    'FOLDERS',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.7,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  LayoutBuilder(
                                    builder: (context, constraints) {
                                      final cardWidth =
                                          (constraints.maxWidth - 10) / 2;
                                      return Wrap(
                                        spacing: 10,
                                        runSpacing: 10,
                                        children: folders.map((f) {
                                          final count = allCardContacts
                                              .where(
                                                  (c) => c.folderName.trim() == f)
                                              .length;
                                          return SizedBox(
                                            width: cardWidth,
                                            child: PressableScale(
                                              onTap: () => setState(
                                                  () => _selectedFolder = f),
                                              pressedScale: 0.97,
                                              child: Material(
                                                color: AppColors.surface,
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                                child: InkWell(
                                                  onTap: () => setState(
                                                      () => _selectedFolder = f),
                                                  onLongPress: () =>
                                                      _confirmDeleteFolder(f),
                                                  borderRadius:
                                                      BorderRadius.circular(16),
                                                  hoverColor: AppColors.blueTint
                                                      .withValues(alpha: 0.45),
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.all(12),
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              16),
                                                      border: Border.all(
                                                          color:
                                                              AppColors.border),
                                                      boxShadow:
                                                          AppColors.cardShadow,
                                                    ),
                                                    child: Row(
                                                      children: [
                                                        Container(
                                                          width: 36,
                                                          height: 36,
                                                          decoration:
                                                              BoxDecoration(
                                                            color: AppColors
                                                                .blueTint,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(11),
                                                          ),
                                                          alignment:
                                                              Alignment.center,
                                                          child: const Icon(
                                                            AppIcons.folder,
                                                            color: AppColors
                                                                .brandBlue,
                                                            size: 18,
                                                          ),
                                                        ),
                                                        const SizedBox(width: 10),
                                                        Expanded(
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              Text(
                                                                f,
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style:
                                                                    const TextStyle(
                                                                  fontSize: 12.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: AppColors
                                                                      .textPrimary,
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                  height: 1),
                                                              Text(
                                                                '$count card(s)',
                                                                style:
                                                                    const TextStyle(
                                                                  fontSize: 11,
                                                                  color: AppColors
                                                                      .textSecondary,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 18),
                                ],

                                if (_contactFilter != 'folders') ...[
                                  const Text(
                                    'BUSINESS CARDS',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.7,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  if (displayContacts.isEmpty)
                                    Container(
                                      padding: const EdgeInsets.all(24),
                                      decoration: BoxDecoration(
                                        color: AppColors.surface,
                                        borderRadius: BorderRadius.circular(16),
                                        border:
                                            Border.all(color: AppColors.border),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        query.isNotEmpty
                                            ? 'No contacts match "$query"'
                                            : 'No business cards saved yet',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    )
                                  else
                                    ...displayContacts.map((contact) {
                                      return ContactCard(
                                        contact: contact,
                                        showViewButton: !_isSelectionMode,
                                        isSelected:
                                            _selectedIds.contains(contact.id),
                                        onLongPress: () =>
                                            _toggleSelection(contact.id),
                                        onViewDetails: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  ContactDetailsScreen(
                                                contact: contact,
                                              ),
                                            ),
                                          );
                                        },
                                        onTap: () {
                                          if (_isSelectionMode) {
                                            _toggleSelection(contact.id);
                                          } else {
                                            showContactQuickDetailSheet(
                                              context,
                                              contact,
                                            );
                                          }
                                        },
                                      );
                                    }),
                                ],
                              ],
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    ),
    );
  }
}
