import 'dart:async';

import 'package:flutter/material.dart';

import '../models/suggested_creator.dart';

class MentionAutocompleteField extends StatefulWidget {
  const MentionAutocompleteField({
    super.key,
    required this.controller,
    required this.suggestions,
    this.fieldKey,
    this.hintText,
    this.autofocus = false,
    this.minLines = 1,
    this.maxLines = 1,
    this.maxLength,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final Future<List<SuggestedCreator>> Function(String query)? suggestions;
  final Key? fieldKey;
  final String? hintText;
  final bool autofocus;
  final int minLines;
  final int maxLines;
  final int? maxLength;
  final ValueChanged<String>? onSubmitted;

  @override
  State<MentionAutocompleteField> createState() =>
      _MentionAutocompleteFieldState();
}

class _MentionAutocompleteFieldState extends State<MentionAutocompleteField> {
  Timer? _debounce;
  List<SuggestedCreator> _items = const [];
  int _generation = 0;
  int? _tokenStart;

  void _changed(String text) {
    _debounce?.cancel();
    final cursor = widget.controller.selection.baseOffset.clamp(0, text.length);
    final before = text.substring(0, cursor);
    final match = RegExp(
      r'(?<![A-Za-z0-9_.])@([A-Za-z0-9_.]*)$',
    ).firstMatch(before);
    if (match == null || widget.suggestions == null) {
      setState(() {
        _items = const [];
        _tokenStart = null;
      });
      return;
    }
    _tokenStart = match.start;
    final query = match.group(1)!;
    final generation = ++_generation;
    _debounce = Timer(const Duration(milliseconds: 250), () async {
      final items = await widget.suggestions!(query);
      if (mounted && generation == _generation) setState(() => _items = items);
    });
  }

  void _select(SuggestedCreator user) {
    final start = _tokenStart;
    if (start == null) return;
    final text = widget.controller.text;
    final cursor = widget.controller.selection.baseOffset.clamp(
      start,
      text.length,
    );
    final username = user.handle.replaceFirst('@', '');
    final updated =
        '${text.substring(0, start)}@$username ${text.substring(cursor)}';
    widget.controller.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + username.length + 2),
    );
    setState(() => _items = const []);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextField(
        key: widget.fieldKey,
        controller: widget.controller,
        autofocus: widget.autofocus,
        minLines: widget.minLines,
        maxLines: widget.maxLines,
        maxLength: widget.maxLength,
        onChanged: _changed,
        onSubmitted: widget.onSubmitted,
        decoration: InputDecoration(
          hintText: widget.hintText,
          alignLabelWithHint: true,
        ),
      ),
      if (_items.isNotEmpty)
        Card(
          key: const ValueKey('mention-suggestions'),
          margin: EdgeInsets.zero,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220),
            child: ListView(
              shrinkWrap: true,
              children: _items
                  .map(
                    (user) => ListTile(
                      key: ValueKey('mention-${user.userId}'),
                      leading: CircleAvatar(
                        backgroundImage: user.avatarUrl.isEmpty
                            ? null
                            : NetworkImage(user.avatarUrl),
                      ),
                      title: Text(user.name),
                      subtitle: Text(user.handle),
                      onTap: () => _select(user),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
    ],
  );
}
