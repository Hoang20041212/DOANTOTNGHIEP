import 'package:flutter/material.dart';

class ClickablePostText extends StatelessWidget {
  const ClickablePostText({
    super.key,
    required this.text,
    this.mentionUserIds = const {},
    this.onHashtag,
    this.onMention,
    this.style,
  });

  final String text;
  final Map<String, String> mentionUserIds;
  final ValueChanged<String>? onHashtag;
  final ValueChanged<String>? onMention;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final pattern = RegExp(
      r'(?<![\p{L}\p{N}_])#[\p{L}\p{N}_]{1,50}|(?<![\p{L}\p{N}_.])@[A-Za-z0-9_.]{1,30}',
      unicode: true,
    );
    final parts = <Widget>[];
    var cursor = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > cursor) {
        parts.add(Text(text.substring(cursor, match.start), style: style));
      }
      final token = match.group(0)!;
      final isHashtag = token.startsWith('#');
      final username = token.substring(1).toLowerCase();
      final userId = mentionUserIds[username];
      final enabled = isHashtag
          ? onHashtag != null
          : onMention != null && userId != null;
      parts.add(
        InkWell(
          key: ValueKey('post-token-$token'),
          onTap: !enabled
              ? null
              : () => isHashtag
                    ? onHashtag!(token.substring(1))
                    : onMention!(userId!),
          child: Text(
            token,
            style: style?.copyWith(
              color: enabled ? Theme.of(context).colorScheme.primary : null,
              fontWeight: enabled ? FontWeight.w700 : null,
            ),
          ),
        ),
      );
      cursor = match.end;
    }
    if (cursor < text.length) {
      parts.add(Text(text.substring(cursor), style: style));
    }
    return Wrap(children: parts);
  }
}
