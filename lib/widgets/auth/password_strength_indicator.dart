import 'package:flutter/material.dart';

import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_theme.dart';

class PasswordStrengthIndicator extends StatelessWidget {
  const PasswordStrengthIndicator({super.key, required this.password});

  final String password;

  int get _score {
    if (password.isEmpty) return 0;
    var value = 0;
    if (password.length >= 8) value++;
    if (RegExp(r'[A-Za-z]').hasMatch(password) &&
        RegExp(r'\d').hasMatch(password)) {
      value++;
    }
    if (password.length >= 12 || RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
      value++;
    }
    return value;
  }

  @override
  Widget build(BuildContext context) {
    final score = _score;
    final label = switch (score) {
      0 => '',
      1 => 'Yếu',
      2 => 'Trung bình',
      _ => 'Mạnh',
    };
    final color = switch (score) {
      0 => Theme.of(context).colorScheme.outlineVariant,
      1 => Theme.of(context).colorScheme.error,
      2 => const Color(0xFFE5A830),
      _ => AppTheme.success,
    };
    return Semantics(
      label: label.isEmpty ? 'Chưa nhập mật khẩu' : 'Độ mạnh mật khẩu: $label',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: List.generate(3, (index) {
              return Expanded(
                child: Container(
                  height: 4,
                  margin: EdgeInsets.only(
                    right: index == 2 ? 0 : AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: index < score
                        ? color
                        : Theme.of(context).colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              );
            }),
          ),
          if (label.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Độ mạnh: $label',
              key: const ValueKey('password-strength-label'),
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: color),
            ),
          ],
        ],
      ),
    );
  }
}
