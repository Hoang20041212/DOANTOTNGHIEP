import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/app_routes.dart';
import '../../data/auth_controller.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/auth/auth_layout.dart';
import '../../widgets/auth/auth_text_field.dart';
import '../../widgets/auth/password_strength_indicator.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.controller});

  final AuthController controller;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _acceptedTerms = false;
  bool _showTermsError = false;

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
    _name.dispose();
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  String? _emailValidator(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Email không được để trống';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Email chưa đúng định dạng';
    }
    return null;
  }

  String? _passwordValidator(String? value) {
    final password = value ?? '';
    if (password.length < 8) return 'Mật khẩu cần ít nhất 8 ký tự';
    if (!RegExp(r'[A-Za-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password)) {
      return 'Mật khẩu cần có chữ và số';
    }
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    widget.controller.clearError();
    final valid = _formKey.currentState!.validate();
    setState(() => _showTermsError = !_acceptedTerms);
    if (!valid || !_acceptedTerms) return;
    final success = await widget.controller.register(
      displayName: _name.text,
      username: _username.text,
      email: _email.text,
      password: _password.text,
    );
    if (!success || !mounted) return;
  }

  @override
  Widget build(BuildContext context) {
    final error = widget.controller.errorMessage;
    return AuthLayout(
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          child: Column(
            key: const ValueKey('register-screen'),
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Tạo tài khoản Lume',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Bắt đầu chia sẻ không gian của riêng bạn',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              AuthTextField(
                fieldKey: const ValueKey('register-name'),
                controller: _name,
                label: 'Tên hiển thị',
                icon: Icons.badge_outlined,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                validator: (value) {
                  final name = value?.trim() ?? '';
                  if (name.length < 2 || name.length > 50) {
                    return 'Tên hiển thị cần từ 2–50 ký tự';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              AuthTextField(
                fieldKey: const ValueKey('register-username'),
                controller: _username,
                label: 'Username',
                icon: Icons.alternate_email_rounded,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newUsername],
                validator: (value) {
                  final username = value?.trim() ?? '';
                  if (username.isEmpty) return 'Username không được để trống';
                  if (!RegExp(r'^[A-Za-z0-9_.]+$').hasMatch(username)) {
                    return 'Chỉ dùng chữ, số, dấu _ hoặc .';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              AuthTextField(
                fieldKey: const ValueKey('register-email'),
                controller: _email,
                label: 'Email',
                icon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                validator: _emailValidator,
              ),
              const SizedBox(height: AppSpacing.md),
              AuthTextField(
                fieldKey: const ValueKey('register-password'),
                visibilityKey: const ValueKey('register-password-visibility'),
                controller: _password,
                label: 'Mật khẩu',
                icon: Icons.lock_outline_rounded,
                password: true,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                validator: _passwordValidator,
              ),
              const SizedBox(height: AppSpacing.sm),
              PasswordStrengthIndicator(password: _password.text),
              const SizedBox(height: AppSpacing.md),
              AuthTextField(
                fieldKey: const ValueKey('register-confirm-password'),
                visibilityKey: const ValueKey('register-confirm-visibility'),
                controller: _confirmPassword,
                label: 'Xác nhận mật khẩu',
                icon: Icons.lock_reset_rounded,
                password: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                validator: (value) => value != _password.text
                    ? 'Mật khẩu xác nhận không khớp'
                    : null,
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: AppSpacing.sm),
              CheckboxListTile(
                key: const ValueKey('register-terms'),
                value: _acceptedTerms,
                onChanged: (value) => setState(() {
                  _acceptedTerms = value ?? false;
                  _showTermsError = false;
                }),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text(
                  'Tôi đồng ý với Điều khoản sử dụng và Chính sách quyền riêng tư',
                ),
              ),
              if (_showTermsError)
                Text(
                  'Bạn cần đồng ý với điều khoản để tiếp tục',
                  key: const ValueKey('terms-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              if (error != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  key: const ValueKey('register-error'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(AppRadius.medium),
                  ),
                  child: Text(error),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('register-submit'),
                  onPressed: widget.controller.isLoading ? null : _submit,
                  child: widget.controller.isLoading
                      ? const SizedBox.square(
                          key: ValueKey('register-loading'),
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Tạo tài khoản'),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Center(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('Đã có tài khoản?'),
                    TextButton(
                      key: const ValueKey('back-to-login'),
                      onPressed: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go(AppRoutes.login);
                        }
                      },
                      child: const Text('Đăng nhập'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
