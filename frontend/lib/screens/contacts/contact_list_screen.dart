import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/csv_export_helper.dart';
import '../../core/utils/document_scanner_helper.dart';
import '../../core/utils/helpers.dart';
import '../../models/contact_model.dart';
import '../../providers/contact_provider.dart';
import '../../widgets/contact_card.dart';
import '../../widgets/empty_state.dart';
import '../scanner/ocr_processing_screen.dart';
import 'contact_details_screen.dart';

class ContactListScreen extends StatefulWidget {
  const ContactListScreen({super.key});

  @override
  State<ContactListScreen> createState() => _ContactListScreenState();
}

class _ContactListScreenState extends State<ContactListScreen> {
  final _searchController = TextEditingController();
  bool _isExporting = false;
  String _selectedFolder = 'All';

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
    Provider.of<ContactProvider>(context, listen: false).searchContacts(val);
  }

  Future<void> _showCreateFolderDialog() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Folder'),
        content: TextField(
          controller: controller,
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
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty && mounted) {
      await Provider.of<ContactProvider>(context, listen: false).addFolder(name);
      setState(() => _selectedFolder = name);
      if (mounted) {
        Helpers.showSnackBar(context, 'Folder "$name" created!', isSuccess: true);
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
      if (allContacts.isEmpty) {
        Helpers.showSnackBar(context, 'No contacts to export', isError: true);
        return;
      }
      final msg = await CsvExportHelper.exportContactsToCsv(allContacts);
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

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Contacts Directory'),
        actions: [
          IconButton(
            icon: const Icon(Icons.create_new_folder_outlined, color: AppColors.textPrimary),
            tooltip: 'Create Folder',
            onPressed: _showCreateFolderDialog,
          ),
          // Export CSV / Excel
          IconButton(
            icon: _isExporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_rounded, color: AppColors.textPrimary),
            tooltip: 'Export CSV / Excel',
            onPressed: _isExporting ? null : _exportCsv,
          ),
          // Sort Menu
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort_rounded, color: AppColors.textPrimary),
            tooltip: 'Sort By',
            initialValue: contactProvider.sortBy,
            onSelected: (val) {
              contactProvider.setSortBy(val);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'newest', child: Text('Newest First')),
              const PopupMenuItem(value: 'oldest', child: Text('Oldest First')),
              const PopupMenuItem(value: 'name-asc', child: Text('Name (A-Z)')),
              const PopupMenuItem(value: 'company-asc', child: Text('Company (A-Z)')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Input Bar
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search by name, company, email, phone...',
                prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.textSecondary),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),

          const Divider(height: 1, color: AppColors.border),

          // Contact List or Empty State
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => contactProvider.fetchContacts(refresh: true),
              color: AppColors.primary,
              child: contactProvider.isLoading && contactProvider.contacts.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : contactProvider.contacts.isEmpty
                      ? EmptyState(
                          icon: Icons.person_search_outlined,
                          title: 'No Contacts Found',
                          subtitle: contactProvider.searchQuery.isNotEmpty
                              ? 'No results matching "${contactProvider.searchQuery}". Try different keywords.'
                              : 'You haven\'t saved any business card contacts yet.',
                          buttonText: 'Scan Business Card',
                          onButtonPressed: () async {
                            try {
                              final images = await DocumentScannerHelper.scanCards(
                                isBatch: false,
                                pageLimit: 1,
                              );
                              if (images.isNotEmpty && context.mounted) {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => OcrProcessingScreen(cardImageFile: images.first),
                                  ),
                                );
                              }
                            } catch (e) {
                              final isCancelled = e.toString().toLowerCase().contains('cancel');
                              if (context.mounted && !isCancelled) {
                                Helpers.showSnackBar(context, 'Document scanner error: $e', isError: true);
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

                            final folders = contactProvider.allFolderNames;

                            if (_selectedFolder != 'All') {
                              final folderContacts = allCardContacts
                                  .where((c) => c.folderName.trim() == _selectedFolder)
                                  .toList();
                              return Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                                    color: AppColors.surface,
                                    child: Row(
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                                          onPressed: () => setState(() => _selectedFolder = 'All'),
                                        ),
                                        const Icon(Icons.folder_open, color: AppColors.brandBlue, size: 20),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            '$_selectedFolder (${folderContacts.length})',
                                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (folderContacts.isNotEmpty)
                                          TextButton.icon(
                                            onPressed: () {
                                              final summary = folderContacts
                                                  .map((c) =>
                                                      '${c.personName}${c.companyName.isNotEmpty ? ' (${c.companyName})' : ''} - ${c.phone} ${c.email}')
                                                  .join('\n');
                                              Share.share('$_selectedFolder\n\n$summary');
                                            },
                                            icon: const Icon(Icons.share_outlined, size: 16),
                                            label: const Text('Share'),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: folderContacts.isEmpty
                                        ? const Center(
                                            child: Text(
                                              'No cards in this folder yet.',
                                              style: TextStyle(color: AppColors.textSecondary),
                                            ),
                                          )
                                        : ListView.builder(
                                            padding: const EdgeInsets.all(16),
                                            itemCount: folderContacts.length,
                                            itemBuilder: (ctx, index) {
                                              final ContactModel contact = folderContacts[index];
                                              return ContactCard(
                                                contact: contact,
                                                onTap: () {
                                                  Navigator.of(context).push(
                                                    MaterialPageRoute(
                                                      builder: (_) => ContactDetailsScreen(contact: contact),
                                                    ),
                                                  );
                                                },
                                              );
                                            },
                                          ),
                                  ),
                                ],
                              );
                            }

                            final unfolderedContacts = allCardContacts
                                .where((c) => c.folderName.trim().isEmpty)
                                .toList();

                            return ListView(
                              padding: const EdgeInsets.all(16),
                              children: [
                                if (folders.isNotEmpty) ...[
                                  const Text(
                                    'Folders',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  GridView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      mainAxisSpacing: 10,
                                      crossAxisSpacing: 10,
                                      childAspectRatio: 2.3,
                                    ),
                                    itemCount: folders.length,
                                    itemBuilder: (_, idx) {
                                      final f = folders[idx];
                                      final count = allCardContacts
                                          .where((c) => c.folderName.trim() == f)
                                          .length;
                                      return InkWell(
                                        onTap: () => setState(() => _selectedFolder = f),
                                        borderRadius: BorderRadius.circular(12),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                          decoration: BoxDecoration(
                                            color: AppColors.surface,
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: AppColors.border),
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(Icons.folder_rounded,
                                                  color: AppColors.warning, size: 28),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      f,
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontWeight: FontWeight.w700,
                                                        fontSize: 13.5,
                                                      ),
                                                    ),
                                                    Text(
                                                      '$count card(s)',
                                                      style: const TextStyle(
                                                        fontSize: 11.5,
                                                        color: AppColors.textSecondary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 18),
                                ],
                                ...unfolderedContacts.map(
                                  (contact) => ContactCard(
                                    contact: contact,
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => ContactDetailsScreen(contact: contact),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }
}
