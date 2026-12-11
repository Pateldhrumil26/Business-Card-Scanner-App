import 'package:flutter/material.dart';
import 'package:frontend/features/document_scanner/models/document_model.dart';
import 'package:frontend/features/document_scanner/services/document_storage_service.dart';

class DocumentProvider with ChangeNotifier {
  final List<DocumentModel> _documents = [];
  bool _isLoading = false;
  String _selectedCategory = 'All Documents';
  String _searchQuery = '';
  String _sortBy = 'newest';
  String? _errorMessage;

  List<DocumentModel> get documents => List.unmodifiable(_documents);
  bool get isLoading => _isLoading;
  String get selectedCategory => _selectedCategory;
  String get searchQuery => _searchQuery;
  String get sortBy => _sortBy;
  String? get errorMessage => _errorMessage;

  Future<void> fetchDocuments({
    String? category,
    String? searchQuery,
    String? sortBy,
  }) async {
    if (category != null) _selectedCategory = category;
    if (searchQuery != null) _searchQuery = searchQuery;
    if (sortBy != null) _sortBy = sortBy;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final items = await DocumentStorageService.fetchDocuments(
        category: _selectedCategory,
        searchQuery: _searchQuery,
        sortBy: _sortBy,
      );
      _documents
        ..clear()
        ..addAll(items);
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> deleteDocument(DocumentModel doc) async {
    await DocumentStorageService.deleteDocument(doc);
    _documents.removeWhere((d) => d.id == doc.id);
    notifyListeners();
  }
}
