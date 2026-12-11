import 'package:flutter/material.dart';
import 'package:frontend/features/qr_scanner/models/qr_share_model.dart';
import 'package:frontend/features/qr_scanner/services/qr_share_service.dart';

class QrGeneratorProvider with ChangeNotifier {
  final List<QrShareModel> _shares = [];
  bool _isLoading = false;
  bool _isCreating = false;
  String? _errorMessage;

  List<QrShareModel> get shares => List.unmodifiable(_shares);
  bool get isLoading => _isLoading;
  bool get isCreating => _isCreating;
  String? get errorMessage => _errorMessage;

  Future<void> fetchShares() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final items = await QrShareService.listShareLinks(page: 1, pageSize: 30);
      _shares
        ..clear()
        ..addAll(items);
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<QrShareModel?> createShareLink({
    required String category,
    required String title,
    required Map<String, dynamic> sharedData,
    required String linkType,
    required String expiryOption,
  }) async {
    _isCreating = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final created = await QrShareService.createShareLink(
        category: category,
        title: title,
        sharedData: sharedData,
        linkType: linkType,
        expiryOption: expiryOption,
      );
      _shares.insert(0, created);
      _isCreating = false;
      notifyListeners();
      return created;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isCreating = false;
      notifyListeners();
      return null;
    }
  }

  Future<bool> revokeShare(String shareId) async {
    try {
      await QrShareService.revokeShareLink(shareId);
      await fetchShares();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }
}
