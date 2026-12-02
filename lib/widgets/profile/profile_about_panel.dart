import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../utils/social_count_formatter.dart';

class ProfileAboutPanel extends StatelessWidget {
  const ProfileAboutPanel({super.key, required this.profile, this.card = true});

  final UserProfile profile;
  final bool card;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Giới thiệu',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: AppSpacing.md),
        _Info(Icons.auto_awesome_outlined, profile.creatorCategory),
        _Info(Icons.location_on_outlined, profile.location),
        if (profile.website.isNotEmpty)
          _Info(Icons.link_rounded, profile.website),
        _Info(Icons.calendar_month_outlined, 'Tham gia ${profile.joinedAt}'),
        _Info(
          Icons.favorite_border_rounded,
          '${formatSocialCount(profile.totalLikes)} lượt thích',
        ),
      ],
    );
    if (!card) return content;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.extraLarge),
        border: Border.all(
          color: Theme.of(
            context,
          ).colorScheme.outlineVariant.withValues(alpha: .65),
        ),
      ),
      child: content,
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(text, style: const TextStyle(height: 1.35))),
      ],
    ),
  );
}
