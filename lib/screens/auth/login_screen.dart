import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/app_routes.dart';
import '../../data/auth_controller.dart';
import '../../data/auth_mock_data.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/auth/auth_layout.dart';
import '../../widgets/auth/auth_social_button.dart';
import '../../widgets/auth/auth_text_field.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.controller});

  final AuthController controller;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _remember = true;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _validateIdentifier(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Vui lòng nhập email hoặc username';
    if (text.contains('@') &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text)) {
      return 'Email chưa đúng định dạng';
    }
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    widget.controller.clearError();
    if (!_formKey.currentState!.validate()) return;
    await widget.controller.login(
      identifier: _identifier.text,
      password: _password.text,
    );
  }

  void _socialPlaceholder(String provider) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$provider Sign-In hiện là chức năng demo và sẽ được tích hợp cùng OAuth.',
        ),
      ),
    );
  }

  Future<void> _openForgot() async {
    final reset = await context.push<bool>(AppRoutes.forgotPassword);
    if (reset == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mật khẩu đã được cập nhật')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = widget.controller.errorMessage;
    return AuthLayout(
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          child: Column(
            key: const ValueKey('login-screen'),
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Chào mừng trở lại',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Đăng nhập để tiếp tục khám phá Lume',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              AuthTextField(
                fieldKey: const ValueKey('login-identifier'),
                controller: _identifier,
                label: 'Email hoặc Username',
                icon: Icons.alternate_email_rounded,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [
                  AutofillHints.email,
                  AutofillHints.username,
                ],
                validator: _validateIdentifier,
              ),
              const SizedBox(height: AppSpacing.md),
              AuthTextField(
                fieldKey: const ValueKey('login-password'),
                visibilityKey: const ValueKey('login-password-visibility'),
                controller: _password,
                label: 'Mật khẩu',
                icon: Icons.lock_outline_rounded,
                password: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                validator: (value) => value == null || value.isEmpty
                    ? 'Vui lòng nhập mật khẩu'
                    : null,
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: CheckboxListTile(
                      key: const ValueKey('remember-login'),
                      value: _remember,
                      onChanged: (value) =>
                          setState(() => _remember = value ?? false),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      dense: true,
                      title: const Text('Ghi nhớ đăng nhập'),
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('forgot-password-link'),
                    onPressed: _openForgot,
                    child: const Text('Quên mật khẩu?'),
                  ),
                ],
              ),
              if (error != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  key: const ValueKey('auth-error'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(AppRadius.medium),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          error,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('login-submit'),
                  onPressed: widget.controller.isLoading ? null : _submit,
                  child: widget.controller.isLoading
                      ? const SizedBox.square(
                          key: ValueKey('auth-loading'),
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Đăng nhập'),
                ),
              ),
              if (kDebugMode) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  key: const ValueKey('demo-account'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primaryContainer.withValues(alpha: .5),
                    borderRadius: BorderRadius.circular(AppRadius.medium),
                  ),
                  child: Text(
                    'Tài khoản demo\n${AuthMockData.demoEmail}  ·  ${AuthMockData.demoPassword}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: Text(
                      'hoặc',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              AuthSocialButton(
                key: const ValueKey('google-login-button'),
                label: 'Tiếp tục với Google',
                icon: const Text(
                  'G',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
                onPressed: () => _socialPlaceholder('Google'),
              ),
              const SizedBox(height: AppSpacing.sm),
              AuthSocialButton(
                key: const ValueKey('facebook-login-button'),
                label: 'Tiếp tục với Facebook',
                icon: const Icon(Icons.facebook_rounded),
                onPressed: () => _socialPlaceholder('Facebook'),
              ),
              const SizedBox(height: AppSpacing.lg),
              Center(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('Chưa có tài khoản?'),
                    TextButton(
                      key: const ValueKey('open-register'),
                      onPressed: () => context.push<void>(AppRoutes.register),
                      child: const Text('Đăng ký'),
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
