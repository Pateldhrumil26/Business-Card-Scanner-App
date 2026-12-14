import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/auth/providers/auth_provider.dart';
import 'package:frontend/shared/widgets/app_buttons.dart';
import 'package:frontend/shared/widgets/app_text_field.dart';
import 'package:frontend/features/admin/screens/admin_navigation_screen.dart';
import 'package:frontend/features/navigation/screens/main_navigation_screen.dart';
import 'package:frontend/features/auth/screens/set_new_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final success = await authProvider.login(
      email: _emailController.text.trim(),
      password: _passwordController.text.trim(),
    );

    if (!mounted) return;

    if (success) {
      Helpers.showSnackBar(context, 'Login successful!', isSuccess: true);
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) {
            if (authProvider.mustChangePassword) {
              return const SetNewPasswordScreen();
            }
            return authProvider.isAdmin
                ? const AdminNavigationScreen()
                : const MainNavigationScreen();
          },
        ),
      );
    } else {
      Helpers.showSnackBar(
        context,
        authProvider.errorMessage ?? 'Invalid email or password.',
        isError: true,
      );
    }
  }

  Future<void> _showForgotPasswordDialog() async {
    final emailCtrl = TextEditingController(text: _emailController.text.trim());
    final dialogFormKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        title: const Text('Forgot Password'),
        content: SizedBox(
          width: 400,
          child: Form(
            key: dialogFormKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Enter your registered Email or Login ID. We will automatically send a new temporary password to your email.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email or Login ID *',
                    prefixIcon: Icon(Icons.email_outlined, size: 18),
                  ),
                  validator: (val) {
                    final v = val?.trim() ?? '';
                    if (v.isEmpty) return 'Please enter your email or login ID';
                    if (v.contains('@') && !RegExp(r'^\S+@\S+\.\S+$').hasMatch(v)) {
                      return 'Please enter a valid email';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (dialogFormKey.currentState!.validate()) {
                Navigator.of(ctx).pop(true);
              }
            },
            child: const Text('Send New Password'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final err = await authProvider.forgotPassword(identifier: emailCtrl.text);
      if (!mounted) return;
      if (err == null) {
        _emailController.text = emailCtrl.text.trim();
        _passwordController.clear();
        Helpers.showSnackBar(
          context,
          'New temporary password sent to your email! Please sign in.',
          isSuccess: true,
        );
      } else {
        Helpers.showSnackBar(context, err, isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Brand Logo
                  Center(
                    child: Image.asset(
                      'assets/images/hero_logo.png',
                      width: 240,
                      height: 105,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Email or Login ID Field
                  CustomTextField(
                    controller: _emailController,
                    label: 'Email or Login ID',
                    hint: 'Enter your email or login ID',
                    prefixIcon: Icons.person_outline,
                    keyboardType: TextInputType.emailAddress,
                    isRequired: true,
                    validator: (val) {
                      final v = val?.trim() ?? '';
                      if (v.isEmpty) {
                        return 'Please enter your email or login ID';
                      }
                      if (v.contains('@') && !RegExp(r'^\S+@\S+\.\S+$').hasMatch(v)) {
                        return 'Please enter a valid email';
                      }
                      if (!v.contains('@') && (v.length < 3 || v.contains(' '))) {
                        return 'Please enter a valid login ID';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Password Field
                  CustomTextField(
                    controller: _passwordController,
                    label: 'Password',
                    hint: '••••••••',
                    prefixIcon: Icons.lock_outline,
                    obscureText: _obscurePassword,
                    isRequired: true,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        size: 20,
                        color: AppColors.textSecondary,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                    validator: (val) {
                      if (val == null || val.isEmpty) {
                        return 'Please enter your password';
                      }
                      if (val.length < 6) {
                        return 'Password must be at least 6 characters';
                      }
                      return null;
                    },
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: authProvider.isLoading ? null : _showForgotPasswordDialog,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        'Forgot Password?',
                        style: TextStyle(
                          color: AppColors.brandBlue,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Sign In Button
                  AppButton(
                    text: 'Sign In',
                    isLoading: authProvider.isLoading,
                    onPressed: _handleLogin,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
