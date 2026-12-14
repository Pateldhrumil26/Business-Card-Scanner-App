import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/core/utils/vcf_helper.dart';
import 'package:frontend/features/contacts/models/contact_model.dart';

class ContactProvider with ChangeNotifier {
  SupabaseClient get _supabase => SupabaseConfig.client;

  List<ContactModel> _contacts = [];
  List<String> _companies = [];
  List<String> _savedFolders = [];
  String _activeFolder = '';
  bool _isLoading = false;
  String? _errorMessage;

  String _searchQuery = '';
  String? _selectedCompany;
  String _sortBy = 'newest';
  int _page = 1;
  int _totalPages = 1;
  int _totalContacts = 0;

  List<ContactModel> get contacts => _contacts;
  List<String> get companies => _companies;
  List<String> get allFolderNames {
    final set = <String>{
      ..._savedFolders,
      ..._contacts.map((c) => c.folderName.trim()).where((f) => f.isNotEmpty),
    };
    return set.toList();
  }

  String get activeFolder => _activeFolder;

  void setActiveFolder(String folder) {
    _activeFolder = folder.trim();
  }

  Future<void> loadFolders() async {
    final prefs = await SharedPreferences.getInstance();
    final localList = prefs.getStringList('contact_folders') ?? [];
    final metaRaw = _supabase.auth.currentUser?.userMetadata?['saved_folders'];
    final cloudList = metaRaw is List
        ? metaRaw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
        : <String>[];
    _savedFolders = <String>{...cloudList, ...localList}.toList();
    await prefs.setStringList('contact_folders', _savedFolders);
    notifyListeners();
  }

  Future<void> addFolder(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final list = <String>{trimmed, ..._savedFolders}.toList();
    await prefs.setStringList('contact_folders', list);
    _savedFolders = list;
    notifyListeners();
    try {
      await _supabase.auth.updateUser(
        UserAttributes(data: {'saved_folders': list}),
      );
    } catch (_) {}
  }

  Future<void> deleteFolder(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final list = _savedFolders.where((f) => f != trimmed).toList();
    await prefs.setStringList('contact_folders', list);
    _savedFolders = list;
    notifyListeners();
    try {
      await _supabase.auth.updateUser(
        UserAttributes(data: {'saved_folders': list}),
      );
    } catch (_) {}
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  String? get selectedCompany => _selectedCompany;
  String get sortBy => _sortBy;
  int get totalPages => _totalPages;
  int get totalContacts => _totalContacts;

  /// Fetch Contacts from Supabase with current filters, search, and pagination
  Future<void> fetchContacts({bool refresh = false}) async {
    if (refresh) {
      _page = 1;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) {
        throw Exception('Not authenticated');
      }

      const int limit = 50;
      final int from = (_page - 1) * limit;
      final int to = from + limit - 1;

      var query = _supabase
          .from('contacts')
          .select('*, business_cards(id, original_image, back_image)')
          .eq('user_id', userId);

      if (_selectedCompany != null && _selectedCompany!.isNotEmpty) {
        query = query.eq('company_name', _selectedCompany!);
      }

      final q = _searchQuery.trim();
      if (q.isNotEmpty) {
        query = query.or(
          'person_name.ilike.%$q%,company_name.ilike.%$q%,phone.ilike.%$q%,email.ilike.%$q%,services_offered.ilike.%$q%',
        );
      }

      String orderColumn = 'created_at';
      bool ascending = false;
      if (_sortBy == 'oldest') {
        orderColumn = 'created_at';
        ascending = true;
      } else if (_sortBy == 'name') {
        orderColumn = 'person_name';
        ascending = true;
      } else if (_sortBy == 'company') {
        orderColumn = 'company_name';
        ascending = true;
      }

      final response = await query
          .order(orderColumn, ascending: ascending)
          .range(from, to)
          .count(CountOption.exact);

      final List rawList = response.data;
      final fetched = rawList
          .map((e) => ContactModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      if (refresh || _page == 1) {
        _contacts = fetched;
      } else {
        _contacts.addAll(fetched);
      }

      _totalContacts = response.count;
      _totalPages = (_totalContacts / limit).ceil().clamp(1, 9999);

      // Refresh distinct company filter chips
      final compRows = await _supabase
          .from('contacts')
          .select('company_name')
          .eq('user_id', userId)
          .neq('company_name', '');

      final distinctCompanies = <String>{};
      for (final row in compRows) {
        final name = (row['company_name'] ?? '').toString().trim();
        if (name.isNotEmpty) distinctCompanies.add(name);
      }
      _companies = distinctCompanies.toList()..sort();
    } on PostgrestException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Failed to load contacts: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Search contacts
  void searchContacts(String query) {
    _searchQuery = query;
    fetchContacts(refresh: true);
  }

  /// Filter contacts by company
  void filterByCompany(String? company) {
    _selectedCompany = company;
    fetchContacts(refresh: true);
  }

  /// Sort contacts
  void setSortBy(String sort) {
    _sortBy = sort;
    fetchContacts(refresh: true);
  }

  static String normalizePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';
    return digits.length > 10 ? digits.substring(digits.length - 10) : digits;
  }

  static String normalizeEmail(String raw) => raw.trim().toLowerCase();

  /// Check if a contact with matching mobile number or email already exists in DB.
  Future<ContactModel?> findDuplicateContact({
    required String phone,
    String alternativePhone = '',
    required String email,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return null;

    final targetPhones = <String>{
      normalizePhone(phone),
      normalizePhone(alternativePhone),
    }..removeWhere((p) => p.isEmpty);
    final targetEmail = normalizeEmail(email);

    if (targetPhones.isEmpty && targetEmail.isEmpty) return null;

    try {
      final rows = await _supabase
          .from('contacts')
          .select('*, business_cards(id, original_image, back_image)')
          .eq('user_id', userId);

      for (final raw in (rows as List)) {
        final c = ContactModel.fromJson(Map<String, dynamic>.from(raw));
        final existingPhones = <String>{
          normalizePhone(c.phone),
          normalizePhone(c.alternativePhone),
        }..removeWhere((p) => p.isEmpty);
        final existingEmail = normalizeEmail(c.email);

        final phoneMatch = targetPhones.isNotEmpty &&
            existingPhones.any((p) => targetPhones.contains(p));
        final emailMatch =
            targetEmail.isNotEmpty && existingEmail == targetEmail;

        if (phoneMatch || emailMatch) {
          return c;
        }
      }
    } catch (e) {
      debugPrint('[Duplicate Check Error]: $e');
    }
    return null;
  }

  /// Fetch all normalized phones & emails for the current user (used in Batch deduplication).
  Future<({Set<String> phones, Set<String> emails})> fetchExistingPhonesAndEmails() async {
    final phones = <String>{};
    final emails = <String>{};
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return (phones: phones, emails: emails);

    try {
      final rows = await _supabase
          .from('contacts')
          .select('phone, alternative_phone, email')
          .eq('user_id', userId);
      for (final raw in (rows as List)) {
        final p1 = normalizePhone((raw['phone'] ?? '').toString());
        final p2 = normalizePhone((raw['alternative_phone'] ?? '').toString());
        final em = normalizeEmail((raw['email'] ?? '').toString());
        if (p1.isNotEmpty) phones.add(p1);
        if (p2.isNotEmpty) phones.add(p2);
        if (em.isNotEmpty) emails.add(em);
      }
    } catch (e) {
      debugPrint('[Fetch Existing Phones/Emails Error]: $e');
    }
    return (phones: phones, emails: emails);
  }

  /// Save new contact to Supabase
  Future<bool> createContact(ContactModel contact) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('Not authenticated');

      final duplicate = await findDuplicateContact(
        phone: contact.phone,
        alternativePhone: contact.alternativePhone,
        email: contact.email,
      );
      if (duplicate != null) {
        final label = duplicate.personName.isNotEmpty
            ? duplicate.personName
            : duplicate.companyName;
        _errorMessage = 'Contact already exists ($label). Duplicate not saved.';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      final inserted = await _supabase
          .from('contacts')
          .insert(contact.toSupabaseJson(userId))
          .select('*, business_cards(id, original_image, back_image)')
          .single();

      final newContact = ContactModel.fromJson(Map<String, dynamic>.from(inserted));
      _contacts.insert(0, newContact);
      _totalContacts += 1;
      if (newContact.companyName.isNotEmpty && !_companies.contains(newContact.companyName)) {
        _companies.add(newContact.companyName);
        _companies.sort();
      }
      _isLoading = false;
      notifyListeners();
      return true;
    } on PostgrestException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Failed to save contact: $e';
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  /// Batch Save multiple contacts at once to Supabase
  Future<int> createBatchContacts(List<ContactModel> contactsList) async {
    if (contactsList.isEmpty) return 0;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('Not authenticated');

      final payload = contactsList.map((c) => c.toSupabaseJson(userId)).toList();
      final insertedList = await _supabase
          .from('contacts')
          .insert(payload)
          .select('*, business_cards(id, original_image, back_image)');

      final createdContacts = (insertedList as List)
          .map((e) => ContactModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      _contacts.insertAll(0, createdContacts);
      _totalContacts += createdContacts.length;
      _isLoading = false;
      notifyListeners();
      return createdContacts.length;
    } on PostgrestException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Failed to batch save contacts: $e';
    }

    _isLoading = false;
    notifyListeners();
    return 0;
  }

  /// Update contact in Supabase
  Future<bool> updateContact(ContactModel contact) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('Not authenticated');

      final updatedRow = await _supabase
          .from('contacts')
          .update(contact.toSupabaseJson(userId))
          .eq('id', contact.id)
          .eq('user_id', userId)
          .select('*, business_cards(id, original_image, back_image)')
          .single();

      final updated = ContactModel.fromJson(Map<String, dynamic>.from(updatedRow));
      final index = _contacts.indexWhere((c) => c.id == contact.id);
      if (index != -1) {
        _contacts[index] = updated;
      }
      _isLoading = false;
      notifyListeners();
      return true;
    } on PostgrestException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Failed to update contact: $e';
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  /// Delete contact from Supabase
  Future<bool> deleteContact(String id) async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('Not authenticated');

      await _supabase
          .from('contacts')
          .delete()
          .eq('id', id)
          .eq('user_id', userId);

      _contacts.removeWhere((c) => c.id == id);
      _totalContacts = _totalContacts > 0 ? _totalContacts - 1 : 0;
      notifyListeners();
      return true;
    } on PostgrestException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Failed to delete contact: $e';
    }
    notifyListeners();
    return false;
  }

  /// Batch-delete multiple selected contacts by ID.
  Future<int> deleteContacts(List<String> ids) async {
    if (ids.isEmpty) return 0;
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('Not authenticated');

      await _supabase
          .from('contacts')
          .delete()
          .inFilter('id', ids)
          .eq('user_id', userId);

      final idSet = ids.toSet();
      final before = _contacts.length;
      _contacts.removeWhere((c) => idSet.contains(c.id));
      final removedCount = before - _contacts.length;
      _totalContacts = (_totalContacts - removedCount).clamp(0, _totalContacts);
      notifyListeners();
      return removedCount > 0 ? removedCount : ids.length;
    } on PostgrestException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Failed to delete contacts: $e';
    }
    notifyListeners();
    return 0;
  }

  /// Generate VCF String locally for instant sharing
  Future<String?> getVcfString(String id) async {
    try {
      final existing = _contacts.where((c) => c.id == id).firstOrNull;
      if (existing != null) {
        return VcfHelper.generateVCard(existing);
      }

      final row = await _supabase
          .from('contacts')
          .select()
          .eq('id', id)
          .maybeSingle();
      if (row != null) {
        return VcfHelper.generateVCard(
          ContactModel.fromJson(Map<String, dynamic>.from(row)),
        );
      }
    } catch (e) {
      debugPrint('[VCF Generation Error]: $e');
    }
    return null;
  }

  /// Fetch all contacts owned by the current user for CSV/Excel export
  Future<List<ContactModel>> fetchAllContactsForExport() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return _contacts;
    final rows = await _supabase
        .from('contacts')
        .select('*, business_cards(id, original_image, back_image)')
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((e) => ContactModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}
