import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:frontend/core/config/supabase_config.dart';
import 'package:frontend/core/constants/app_constants.dart';
import 'package:frontend/features/auth/models/user_model.dart';

class AuthProvider with ChangeNotifier {
  SupabaseClient get _supabase => SupabaseConfig.client;

  UserModel? _user;
  StreamSubscription<AuthState>? _authSub;
  bool _isLoading = false;
  bool _isInitialized = false;
  bool _mustChangePassword = false;
  String? _errorMessage;

  UserModel? get user => _user;
  String? get token => _supabase.auth.currentSession?.accessToken;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  bool get mustChangePassword => _mustChangePassword;
  bool get isAuthenticated =>
      _supabase.auth.currentSession != null && _user != null && _user!.isActive;
  bool get isAdmin => _user?.isAdmin == true && _user?.isActive == true;
  String? get errorMessage => _errorMessage;

  /// Check stored Supabase session and load profile + role on app launch
  Future<bool> checkAuthStatus() async {
    _ensureAuthListener();
    _isLoading = true;
    notifyListeners();

    try {
      final session = _supabase.auth.currentSession;
      final authUser = _supabase.auth.currentUser;

      if (session != null && authUser != null) {
        _mustChangePassword = authUser.userMetadata?['must_change_password'] == true;
        final prefs = await SharedPreferences.getInstance();
        final storedUser = prefs.getString(AppConstants.userKey);
        if (storedUser != null) {
          _user = UserModel.fromJson(jsonDecode(storedUser));
        }

        // Fetch fresh profile (including role & is_active) from `profiles` table
        try {
          final profile = await _supabase
              .from('profiles')
              .select()
              .eq('id', authUser.id)
              .maybeSingle();

          if (profile != null) {
            final resolvedAvatar = profile.containsKey('avatar_url')
                ? profile['avatar_url']
                : authUser.userMetadata?['avatar_url'];
            final loadedUser = UserModel.fromJson({
              ...profile,
              'avatar_url': resolvedAvatar,
            });
            if (!loadedUser.isActive) {
              await _forceDeactivatedSignOut();
              return false;
            }
            _user = loadedUser;
        _mustChangePassword = authUser.userMetadata?['must_change_password'] == true;
          } else {
            final meta = authUser.userMetadata ?? {};
            _user = UserModel(
              id: authUser.id,
              name: (meta['name'] ?? '').toString(),
              email: authUser.email ?? '',
              mobile: (meta['mobile'] ?? '').toString(),
              role: 'user',
              isActive: true,
              createdAt: DateTime.tryParse(authUser.createdAt),
            );
          }

          // Update last_active_at timestamp (best-effort)
          try {
            await _supabase
                .from('profiles')
                .update({'last_active_at': DateTime.now().toUtc().toIso8601String()})
                .eq('id', authUser.id);
          } catch (_) {}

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

  /// User Registration via Supabase Auth (strictly creates 'user' role, never admin)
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
          role: 'user',
          isActive: true,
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

  /// User / Admin Login via Supabase Auth
  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final rawIdentifier = email.trim().toLowerCase();
      final resolvedEmail =
          rawIdentifier.contains('@') ? rawIdentifier : '$rawIdentifier@gmail.com';

      final response = await _supabase.auth.signInWithPassword(
        email: resolvedEmail,
        password: password,
      );

      final authUser = response.user;
      if (authUser != null && response.session != null) {
        final profile = await _supabase
            .from('profiles')
            .select()
            .eq('id', authUser.id)
            .maybeSingle();

        UserModel loadedUser;
        if (profile != null) {
          loadedUser = UserModel.fromJson(profile);
        } else {
          final meta = authUser.userMetadata ?? {};
          loadedUser = UserModel(
            id: authUser.id,
            name: (meta['name'] ?? '').toString(),
            email: authUser.email ?? email.trim().toLowerCase(),
            mobile: (meta['mobile'] ?? '').toString(),
            role: 'user',
            isActive: true,
          );
        }

        if (!loadedUser.isActive) {
          await _forceDeactivatedSignOut();
          return false;
        }

        _user = loadedUser;
        _mustChangePassword = authUser.userMetadata?['must_change_password'] == true;

        // Update last_active_at timestamp (best-effort)
        try {
          await _supabase
              .from('profiles')
              .update({'last_active_at': DateTime.now().toUtc().toIso8601String()})
              .eq('id', authUser.id);
        } catch (_) {}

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

  Future<void> _forceDeactivatedSignOut() async {
    try {
      await _supabase.auth.signOut();
    } catch (_) {}
    _user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.tokenKey);
    await prefs.remove(AppConstants.userKey);
    _errorMessage = 'Your account has been deactivated. Please contact an administrator.';
    _isLoading = false;
    _isInitialized = true;
    notifyListeners();
  }

  /// Update Profile in `profiles` table and Supabase Auth metadata (never modifies role)
  Future<bool> updateProfile({
    required String name,
    required String mobile,
    Uint8List? avatarBytes,
    String? avatarFileName,
    bool removeAvatar = false,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final authUser = _supabase.auth.currentUser;
      if (authUser == null) throw Exception('Not authenticated');

      final trimmedName = name.trim();
      final trimmedMobile = mobile.trim();
      final previousAvatarUrl = _user?.avatarUrl;
      String? newAvatarUrl = removeAvatar ? null : previousAvatarUrl;

      if (removeAvatar &&
          (avatarBytes == null || avatarBytes.isEmpty) &&
          previousAvatarUrl != null &&
          previousAvatarUrl.isNotEmpty) {
        // Best-effort cleanup of old avatar object in Supabase Storage
        const marker = '/business-cards/';
        final idx = previousAvatarUrl.indexOf(marker);
        if (idx != -1) {
          final oldPath = Uri.decodeComponent(
            previousAvatarUrl.substring(idx + marker.length).split('?').first,
          );
          if (oldPath.isNotEmpty) {
            try {
              await _supabase.storage.from('business-cards').remove([oldPath]);
            } catch (_) {}
          }
        }
      }

      if (avatarBytes != null && avatarBytes.isNotEmpty) {
        final rawExt = (avatarFileName ?? 'jpg').split('.').last.toLowerCase();
        final ext = (rawExt == 'png' || rawExt == 'webp' || rawExt == 'jpeg') ? rawExt : 'jpg';
        final mime = ext == 'png'
            ? 'image/png'
            : ext == 'webp'
                ? 'image/webp'
                : 'image/jpeg';
        final storagePath = '${authUser.id}/avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';

        await _supabase.storage.from('business-cards').uploadBinary(
              storagePath,
              avatarBytes,
              fileOptions: FileOptions(upsert: true, contentType: mime),
            );

        newAvatarUrl = _supabase.storage.from('business-cards').getPublicUrl(storagePath);
      }

      await _supabase.auth.updateUser(
        UserAttributes(
          data: {
            'name': trimmedName,
            'mobile': trimmedMobile,
            if (removeAvatar) 'avatar_url': '' else if (newAvatarUrl != null) 'avatar_url': newAvatarUrl,
          },
        ),
      );

      Map<String, dynamic> updated;
      try {
        updated = await _supabase
            .from('profiles')
            .update({
              'name': trimmedName,
              'mobile': trimmedMobile,
              if (removeAvatar) 'avatar_url': null else if (newAvatarUrl != null) 'avatar_url': newAvatarUrl,
            })
            .eq('id', authUser.id)
            .select()
            .single();
      } catch (_) {
        // Fallback if avatar_url column migration hasn't been applied yet
        updated = await _supabase
            .from('profiles')
            .update({
              'name': trimmedName,
              'mobile': trimmedMobile,
            })
            .eq('id', authUser.id)
            .select()
            .single();
      }

      _user = UserModel.fromJson({
        ...updated,
        'avatar_url': removeAvatar ? null : (updated['avatar_url'] ?? newAvatarUrl),
      });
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
    String currentPassword = '',
    required String newPassword,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final email = _supabase.auth.currentUser?.email ?? _user?.email ?? '';
      if (currentPassword.isNotEmpty && email.isNotEmpty) {
        await _supabase.auth.signInWithPassword(
          email: email,
          password: currentPassword,
        );
      }

      await _supabase.auth.updateUser(
        UserAttributes(
          password: newPassword,
          data: {'must_change_password': false},
        ),
      );

      _mustChangePassword = false;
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

  /// Forgot Password: automatically generates a new 6-char temporary password and emails it
  Future<String?> forgotPassword({required String identifier}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final res = await _supabase.functions.invoke(
        'admin-users',
        body: {
          'action': 'forgot_password',
          'identifier': identifier.trim(),
        },
      );

      final data = res.data;
      if (res.status >= 200 && res.status < 300 && data is Map && data['success'] == true) {
        return null;
      }
      if (data is Map && data['message'] != null) {
        return data['message'].toString();
      }
      return 'Failed to send temporary password.';
    } on FunctionException catch (fnErr) {
      final details = fnErr.details;
      if (details is Map && details['message'] != null) {
        return details['message'].toString();
      }
      return fnErr.reasonPhrase ?? 'Failed to send temporary password.';
    } catch (e) {
      return 'Error: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Logout
  Future<void> logout() async {
    try {
      await _supabase.auth.signOut();
    } catch (_) {}
    _user = null;
    _mustChangePassword = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.tokenKey);
    await prefs.remove(AppConstants.userKey);
    notifyListeners();
  }

  void _ensureAuthListener() {
    _authSub ??= _supabase.auth.onAuthStateChange.listen((data) async {
      if (data.event == AuthChangeEvent.signedOut || data.session == null) {
        if (_user != null || _mustChangePassword) {
          _user = null;
          _mustChangePassword = false;
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.remove(AppConstants.tokenKey);
            await prefs.remove(AppConstants.userKey);
          } catch (_) {}
          notifyListeners();
        }
      }
    });
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
