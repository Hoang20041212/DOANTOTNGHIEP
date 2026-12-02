import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/app_routes.dart';
import '../../data/auth_controller.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/auth/auth_layout.dart';
import '../../widgets/auth/auth_text_field.dart';
import '../../widgets/auth/password_strength_indicator.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({
    super.key,
    required this.controller,
    required this.email,
  });

  final AuthController controller;
  final String email;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _token = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _success = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
    _password.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    _password.removeListener(_refresh);
    _token.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.length < 8) return 'Mật khẩu cần ít nhất 8 ký tự';
    if (!RegExp(r'[A-Za-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password)) {
      return 'Mật khẩu cần có chữ và số';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final success = await widget.controller.resetPassword(
      email: widget.email,
      resetToken: _token.text,
      newPassword: _password.text,
    );
    if (success && mounted) setState(() => _success = true);
  }

  void _backToLogin() {
    if (context.canPop()) {
      context.pop(true);
    } else {
      context.go(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      child: Form(
        key: _formKey,
        child: Column(
          key: const ValueKey('reset-password-screen'),
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Đặt lại mật khẩu',
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Tạo mật khẩu mới cho ${widget.email}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            if (!_success) TextFormField(
              controller: _token,
              decoration: const InputDecoration(labelText: 'M? ??t l?i m?t kh?u t? email'),
              autocorrect: false,
            ),
            if (_success) ...[
              const Center(
                child: Column(
                  children: [
                    Icon(Icons.task_alt_rounded, size: 52),
                    SizedBox(height: AppSpacing.md),
                    Text(
                      'Mật khẩu đã được cập nhật',
                      key: ValueKey('reset-success'),
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('reset-back-login'),
                  onPressed: _backToLogin,
                  child: const Text('Quay lại đăng nhập'),
                ),
              ),
            ] else ...[
              AuthTextField(
                fieldKey: const ValueKey('reset-password'),
                visibilityKey: const ValueKey('reset-password-visibility'),
                controller: _password,
                label: 'Mật khẩu mới',
                icon: Icons.lock_outline_rounded,
                password: true,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                validator: _validatePassword,
              ),
              const SizedBox(height: AppSpacing.sm),
              PasswordStrengthIndicator(password: _password.text),
              const SizedBox(height: AppSpacing.md),
              AuthTextField(
                fieldKey: const ValueKey('reset-confirm-password'),
                controller: _confirmPassword,
                label: 'Xác nhận mật khẩu',
                icon: Icons.lock_reset_rounded,
                password: true,
                textInputAction: TextInputAction.done,
                validator: (value) => value != _password.text
                    ? 'Mật khẩu xác nhận không khớp'
                    : null,
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('reset-submit'),
                  onPressed: widget.controller.isLoading ? null : _submit,
                  child: widget.controller.isLoading
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Đặt lại mật khẩu'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
