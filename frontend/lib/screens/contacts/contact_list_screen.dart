import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<ContactProvider>(context, listen: false);
      _searchController.text = provider.searchQuery;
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
                            final cardContacts = contactProvider.contacts
                                .where((c) =>
                                    (c.businessCardId ?? '').isNotEmpty ||
                                    (c.cardImageUrl ?? '').isNotEmpty)
                                .toList();
                            return ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: cardContacts.length,
                              itemBuilder: (ctx, index) {
                                final ContactModel contact = cardContacts[index];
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
