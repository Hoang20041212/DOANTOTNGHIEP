import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/chat_message.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';

class ChatInputBar extends StatefulWidget {
  const ChatInputBar({
    super.key,
    required this.replyingTo,
    required this.replyingToName,
    required this.onCancelReply,
    required this.onSendText,
    required this.onSendImage,
    this.onTypingChanged,
  });

  final ChatMessage? replyingTo;
  final String replyingToName;
  final VoidCallback onCancelReply;
  final ValueChanged<String> onSendText;
  final VoidCallback onSendImage;
  final ValueChanged<String>? onTypingChanged;

  @override
  State<ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends State<ChatInputBar> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text;
    if (text.trim().isEmpty) return;
    widget.onSendText(text);
    _controller.clear();
    setState(() {});
    _focusNode.requestFocus();
  }

  Future<void> _showAttachments() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const ValueKey('attach-image'),
              leading: const Icon(Icons.image_outlined),
              title: const Text('Ảnh'),
              onTap: () {
                Navigator.of(context).pop();
                widget.onSendImage();
              },
            ),
          ],
        ),
      ),
    );
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.enter &&
        !HardwareKeyboard.instance.isShiftPressed) {
      _send();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: .65),
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.replyingTo case final reply?)
              Container(
                key: const ValueKey('chat-reply-preview'),
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: .42),
                  borderRadius: BorderRadius.circular(AppRadius.medium),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.reply_rounded, size: 18),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Đang trả lời ${widget.replyingToName}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            reply.text ?? 'Ảnh',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Hủy trả lời',
                      onPressed: widget.onCancelReply,
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ],
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                  key: const ValueKey('chat-attach-button'),
                  tooltip: 'Đính kèm',
                  onPressed: _showAttachments,
                  icon: const Icon(Icons.add_circle_outline_rounded),
                ),
                Expanded(
                  child: Focus(
                    onKeyEvent: _handleKey,
                    child: TextField(
                      key: const ValueKey('chat-input-field'),
                      controller: _controller,
                      focusNode: _focusNode,
                      minLines: 1,
                      maxLines: 5,
                      keyboardType: TextInputType.multiline,
                      onChanged: (value) {
                        setState(() {});
                        widget.onTypingChanged?.call(value);
                      },
                      decoration: const InputDecoration(
                        hintText: 'Nhắn tin...',
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Emoji',
                  onPressed: () {
                    final selection = _controller.selection;
                    final offset = selection.isValid
                        ? selection.baseOffset
                        : _controller.text.length;
                    _controller.text = _controller.text.replaceRange(
                      offset,
                      offset,
                      '✨',
                    );
                    _controller.selection = TextSelection.collapsed(
                      offset: offset + 1,
                    );
                    setState(() {});
                  },
                  icon: const Icon(Icons.sentiment_satisfied_alt_rounded),
                ),
                IconButton.filled(
                  key: const ValueKey('chat-send-button'),
                  tooltip: 'Gửi',
                  onPressed: _controller.text.trim().isEmpty ? null : _send,
                  icon: const Icon(Icons.arrow_upward_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
