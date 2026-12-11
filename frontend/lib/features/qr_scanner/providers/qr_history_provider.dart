import 'package:flutter/material.dart';
import 'package:frontend/features/qr_scanner/models/qr_scan_model.dart';
import 'package:frontend/features/qr_scanner/services/qr_storage_service.dart';

class QrHistoryProvider with ChangeNotifier {
  final List<QrScanModel> _scans = [];
  bool _isLoading = false;
  bool _hasMore = true;
  int _page = 1;
  String _selectedCategory = 'all';
  String _searchQuery = '';
  String? _errorMessage;

  List<QrScanModel> get scans => List.unmodifiable(_scans);
  bool get isLoading => _isLoading;
  bool get hasMore => _hasMore;
  String get selectedCategory => _selectedCategory;
  String get searchQuery => _searchQuery;
  String? get errorMessage => _errorMessage;

  Future<void> refresh({String? category, String? searchQuery}) async {
    if (category != null) _selectedCategory = category;
    if (searchQuery != null) _searchQuery = searchQuery;
    _page = 1;
    _hasMore = true;
    _scans.clear();
    await loadMore();
  }

  Future<void> loadMore() async {
    if (_isLoading || !_hasMore) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      const pageSize = 20;
      final items = await QrStorageService.fetchHistory(
        page: _page,
        pageSize: pageSize,
        category: _selectedCategory,
        searchQuery: _searchQuery,
      );
      _scans.addAll(items);
      _hasMore = items.length == pageSize;
      if (_hasMore) _page++;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> deleteScan(String id) async {
    await QrStorageService.deleteScan(id);
    _scans.removeWhere((s) => s.id == id);
    notifyListeners();
  }

  Future<void> clearAll() async {
    await QrStorageService.clearAllHistory();
    _scans.clear();
    _hasMore = false;
    notifyListeners();
  }
}
