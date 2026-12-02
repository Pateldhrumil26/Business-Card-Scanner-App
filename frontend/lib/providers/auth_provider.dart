import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/config/supabase_config.dart';
import '../core/constants/app_constants.dart';
import '../models/user_model.dart';

class AuthProvider with ChangeNotifier {
  SupabaseClient get _supabase => SupabaseConfig.client;

  UserModel? _user;
  bool _isLoading = false;
  bool _isInitialized = false;
  String? _errorMessage;

  UserModel? get user => _user;
  String? get token => _supabase.auth.currentSession?.accessToken;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  bool get isAuthenticated => _supabase.auth.currentSession != null && _user != null;
  String? get errorMessage => _errorMessage;

  /// Check stored Supabase session and load profile on app launch
  Future<bool> checkAuthStatus() async {
    _isLoading = true;
    notifyListeners();

    try {
      final session = _supabase.auth.currentSession;
      final authUser = _supabase.auth.currentUser;

      if (session != null && authUser != null) {
        final prefs = await SharedPreferences.getInstance();
        final storedUser = prefs.getString(AppConstants.userKey);
        if (storedUser != null) {
          _user = UserModel.fromJson(jsonDecode(storedUser));
        }

        // Fetch fresh profile from `profiles` table
        try {
          final profile = await _supabase
              .from('profiles')
              .select()
              .eq('id', authUser.id)
              .maybeSingle();

          if (profile != null) {
            _user = UserModel.fromJson(profile);
          } else {
            final meta = authUser.userMetadata ?? {};
            _user = UserModel(
              id: authUser.id,
              name: (meta['name'] ?? '').toString(),
              email: authUser.email ?? '',
              mobile: (meta['mobile'] ?? '').toString(),
              createdAt: DateTime.tryParse(authUser.createdAt),
            );
          }
          await prefs.setString(AppConstants.userKey, jsonEncode(_user!.toJson()));
        } catch (_) {
          // If offline, keep cached user session
          _user ??= UserModel(
            id: authUser.id,
            name: (authUser.userMetadata?['name'] ?? '').toString(),
            email: authUser.email ?? '',
            mobile: (authUser.userMetadata?['mobile'] ?? '').toString(),
          );
        }
      } else {
        _user = null;
      }
    } catch (e) {
      _user = null;
    } finally {
      _isLoading = false;
      _isInitialized = true;
      notifyListeners();
    }

    return isAuthenticated;
  }

  /// User Registration via Supabase Auth
  Future<bool> register({
    required String name,
    required String email,
    required String mobile,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _supabase.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
        data: {
          'name': name.trim(),
          'mobile': mobile.trim(),
        },
      );

      final authUser = response.user;
      if (authUser != null) {
        if (response.session == null) {
          // Email confirmation is enabled in Supabase project settings
          _errorMessage =
              'Account created! Please check your email to confirm your account, then sign in.';
          _isLoading = false;
          notifyListeners();
          return false;
        }

        _user = UserModel(
          id: authUser.id,
          name: name.trim(),
          email: email.trim().toLowerCase(),
          mobile: mobile.trim(),
          createdAt: DateTime.tryParse(authUser.createdAt),
        );

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(AppConstants.userKey, jsonEncode(_user!.toJson()));

        _isLoading = false;
        notifyListeners();
        return true;
      }
    } on AuthException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Registration failed: $e';
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  /// User Login via Supabase Auth
  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _supabase.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );

      final authUser = response.user;
      if (authUser != null && response.session != null) {
        final profile = await _supabase
            .from('profiles')
            .select()
            .eq('id', authUser.id)
            .maybeSingle();

        if (profile != null) {
          _user = UserModel.fromJson(profile);
        } else {
          final meta = authUser.userMetadata ?? {};
          _user = UserModel(
            id: authUser.id,
            name: (meta['name'] ?? '').toString(),
            email: authUser.email ?? email.trim().toLowerCase(),
            mobile: (meta['mobile'] ?? '').toString(),
          );
        }

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(AppConstants.userKey, jsonEncode(_user!.toJson()));

        _isLoading = false;
        notifyListeners();
        return true;
      }
    } on AuthException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Login failed: $e';
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  /// Update Profile in `profiles` table and Supabase Auth metadata
  Future<bool> updateProfile({required String name, required String mobile}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final authUser = _supabase.auth.currentUser;
      if (authUser == null) throw Exception('Not authenticated');

      final trimmedName = name.trim();
      final trimmedMobile = mobile.trim();

      await _supabase.auth.updateUser(
        UserAttributes(data: {'name': trimmedName, 'mobile': trimmedMobile}),
      );

      final updated = await _supabase
          .from('profiles')
          .upsert({
            'id': authUser.id,
            'name': trimmedName,
            'email': authUser.email ?? _user?.email ?? '',
            'mobile': trimmedMobile,
          })
          .select()
          .single();

      _user = UserModel.fromJson(updated);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.userKey, jsonEncode(_user!.toJson()));

      _isLoading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Failed to update profile: $e';
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  /// Change Password via Supabase Auth
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final email = _supabase.auth.currentUser?.email ?? _user?.email ?? '';
      if (email.isNotEmpty) {
        // Re-authenticate to verify currentPassword
        await _supabase.auth.signInWithPassword(
          email: email,
          password: currentPassword,
        );
      }

      await _supabase.auth.updateUser(UserAttributes(password: newPassword));

      _isLoading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Password update failed: $e';
    }

    _isLoading = false;
    notifyListeners();
    return false;
  }

  /// Logout
  Future<void> logout() async {
    try {
      await _supabase.auth.signOut();
    } catch (_) {}
    _user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.tokenKey);
    await prefs.remove(AppConstants.userKey);
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
