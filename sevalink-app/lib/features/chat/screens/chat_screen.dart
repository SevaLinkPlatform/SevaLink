import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';
import '../../../data/models/chat_message.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/chat_provider.dart';
import '../../../shared/widgets/seva_widgets.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final int otherUserId;
  final String otherUserName;
  final String? jobTitle;
  final String? jobBudget;

  const ChatScreen({
    super.key,
    required this.otherUserId,
    this.otherUserName = 'User',
    this.jobTitle,
    this.jobBudget,
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final bool _isTyping = false;
  bool _isUploading = false;

  bool _isImageUrl(String content) {
    final lowercase = content.toLowerCase();
    if (!lowercase.startsWith('http')) return false;
    if (lowercase.contains('/api/public/uploads/')) return true;
    return lowercase.endsWith('.jpg') ||
        lowercase.endsWith('.jpeg') ||
        lowercase.endsWith('.png') ||
        lowercase.endsWith('.gif') ||
        lowercase.endsWith('.webp');
  }

  Future<void> _pickAndSendImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );

    if (pickedFile == null || !mounted) return;

    final bytes = await pickedFile.readAsBytes();
    if (!mounted) return;
    final c = context.sevaColors;

    final sizeInMb = bytes.length / (1024 * 1024);
    if (sizeInMb > 5.0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Selected image exceeds the 5MB size limit.'),
          backgroundColor: c.danger,
        ),
      );
      return;
    }

    setState(() {
      _isUploading = true;
    });

    try {
      final repository = ref.read(chatRepositoryProvider);
      final imageUrl = await repository.uploadAttachment(
        pickedFile.path,
        pickedFile.name,
        bytes,
      );
      if (!mounted) return;

      await ref
          .read(chatNotifierProvider(widget.otherUserId).notifier)
          .sendMessage(
            receiverId: widget.otherUserId,
            content: imageUrl,
          );
      if (!mounted) return;
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to upload image: $e'),
          backgroundColor: context.sevaColors.danger,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
    }
  }

  void _showFullscreenImage(String url) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.center,
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                color: Colors.black,
                width: double.infinity,
                height: double.infinity,
              ),
            ),
            InteractiveViewer(
              panEnabled: true,
              boundaryMargin: const EdgeInsets.all(20),
              minScale: 0.5,
              maxScale: 4.0,
              child: Image.network(
                url,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  );
                },
              ),
            ),
            Positioned(
              top: MediaQuery.of(context).padding.top + 12,
              right: 16,
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.x,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: SevaMotion.enter,
          curve: SevaMotion.easeOut,
        );
      }
    });
  }

  static const List<String> _quickReplies = [
    'On my way',
    'Arrived at location',
    'Could you share a photo?',
  ];

  Future<void> _sendQuickReply(String text) async {
    HapticFeedback.selectionClick();
    await ref
        .read(chatNotifierProvider(widget.otherUserId).notifier)
        .sendMessage(
          receiverId: widget.otherUserId,
          content: text,
        );
    if (!mounted) return;
    _scrollToBottom();
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    _messageController.clear();
    await ref
        .read(chatNotifierProvider(widget.otherUserId).notifier)
        .sendMessage(
          receiverId: widget.otherUserId,
          content: text,
        );
    if (!mounted) return;
    _scrollToBottom();
  }

  String _formatTime(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '';
    try {
      final date = DateTime.parse(dateStr);
      final hour = date.hour;
      final minute = date.minute.toString().padLeft(2, '0');
      final amPm = hour >= 12 ? 'PM' : 'AM';
      final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
      return '$displayHour:$minute $amPm';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.sevaColors;
    final messages = ref.watch(chatNotifierProvider(widget.otherUserId));
    final currentUser = ref.watch(authProvider).user;
    final currentUserId = currentUser?.id ?? 0;

    _scrollToBottom();

    return Scaffold(
      backgroundColor: c.bodyBg,
      body: Column(
        children: [
          // Header
          Container(
            decoration: BoxDecoration(
              color: c.canopyBg,
              border: Border(
                bottom: BorderSide(
                  color: const Color(0xFF3A332F),
                  width: 1,
                ),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      icon: const Icon(
                        LucideIcons.arrowLeft,
                        size: 20,
                        color: Color(0xFFFAF8F5),
                      ),
                      onPressed: () {
                        ref.invalidate(conversationsProvider);
                        context.pop();
                      },
                    ),
                    SevaAvatar(name: widget.otherUserName, radius: 19),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.otherUserName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFFAF8F5),
                            ),
                          ),
                          const Text(
                            'Direct chat',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFFCFC7BA),
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'More options',
                      icon: const Icon(
                        LucideIcons.moreVertical,
                        color: Color(0xFFCFC7BA),
                        size: 20,
                      ),
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Pinned Job-Context Strip
          if (widget.jobTitle != null && widget.jobTitle!.trim().isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: c.cardBg,
                border: Border(bottom: BorderSide(color: c.border, width: 1)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: c.accentSoft,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      LucideIcons.briefcase,
                      color: c.accent,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.jobTitle!.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  if (widget.jobBudget != null &&
                      widget.jobBudget!.trim().isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: ShapeDecoration(
                          color: c.cardBg2,
                          shape: StadiumBorder(
                            side: BorderSide(color: c.border),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.wallet,
                              size: 12,
                              color: c.textMuted,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                widget.jobBudget!.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.textSecondary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: AppTheme.tabularFigures,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

          // Messages
          Expanded(
            child: messages.isEmpty
                ? const SevaEmptyState(
                    icon: LucideIcons.messageSquare,
                    title: 'Start a conversation',
                    message: 'Send a message or photo to discuss job details.',
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    itemCount: messages.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return _buildDateSeparator(c, 'Today');
                      }
                      final message = messages[index - 1];
                      final isSent = message.senderId == currentUserId;
                      return _buildMessageBubble(c, message, isSent);
                    },
                  ),
          ),

          if (_isTyping)
            Padding(
              padding: const EdgeInsets.only(left: 20, bottom: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: c.cardBg2,
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    border: Border.all(color: c.border),
                  ),
                  child: Text(
                    '...',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: c.textMuted,
                    ),
                  ),
                ),
              ),
            ),

          // 1-tap coordination quick-reply pills
          Container(
            width: double.infinity,
            color: c.bodyBg,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _quickReplies
                    .map(
                      (reply) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: SevaTapScale(
                          onTap: () => _sendQuickReply(reply),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: ShapeDecoration(
                              color: c.cardBg,
                              shape: StadiumBorder(
                                side: BorderSide(color: c.border),
                              ),
                            ),
                            child: Text(
                              reply,
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),

          if (_isUploading)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
              color: c.cardBg2,
              child: Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      'Sending image...',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Message Input
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: c.cardBg,
              border: Border(top: BorderSide(color: c.border, width: 1)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Attach image',
                    icon: Icon(
                      LucideIcons.paperclip,
                      color: c.textSecondary,
                      size: 20,
                    ),
                    onPressed: _pickAndSendImage,
                  ),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: c.cardBg2,
                        borderRadius: BorderRadius.circular(
                          AppTheme.radiusControl,
                        ),
                        border: Border.all(color: c.border),
                      ),
                      child: TextField(
                        controller: _messageController,
                        style: TextStyle(color: c.textPrimary, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: 'Type a message...',
                          hintStyle: TextStyle(color: c.textMuted, fontSize: 14),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          filled: false,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 11,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SevaTapScale(
                    onTap: _sendMessage,
                    child: Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: c.accent,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.send,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateSeparator(SevaLinkColors c, String date) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: c.cardBg2,
            borderRadius: BorderRadius.circular(AppTheme.radiusTag),
            border: Border.all(color: c.border),
          ),
          child: Text(
            date,
            style: TextStyle(
              color: c.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMessageBubble(
    SevaLinkColors c,
    ChatMessageModel message,
    bool isSent,
  ) {
    final isImage = _isImageUrl(message.content);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: isSent ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.75,
          ),
          padding: isImage
              ? const EdgeInsets.all(6)
              : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isSent ? c.accent : c.cardBg,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(AppTheme.radiusCard),
              topRight: const Radius.circular(AppTheme.radiusCard),
              bottomLeft: Radius.circular(isSent ? AppTheme.radiusCard : 4),
              bottomRight: Radius.circular(isSent ? 4 : AppTheme.radiusCard),
            ),
            border: isSent ? null : Border.all(color: c.border, width: 1),
          ),
          child: Column(
            crossAxisAlignment:
                isSent ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              if (isImage)
                GestureDetector(
                  onTap: () => _showFullscreenImage(message.content),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                    child: Image.network(
                      message.content,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          width: double.infinity,
                          height: 180,
                          color: c.cardBg2,
                          child: Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: isSent ? Colors.white : c.accent,
                            ),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 20,
                            horizontal: 14,
                          ),
                          decoration: BoxDecoration(
                            color: c.cardBg2,
                            borderRadius: BorderRadius.circular(
                              AppTheme.radiusControl,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.broken_image_outlined,
                                color: c.textMuted,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Error loading image',
                                  style: TextStyle(
                                    color: c.textMuted,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                )
              else
                Text(
                  message.content,
                  style: TextStyle(
                    fontSize: 14,
                    color: isSent ? Colors.white : c.textPrimary,
                    height: 1.4,
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                _formatTime(message.createdAt),
                style: TextStyle(
                  fontSize: 11,
                  color: isSent
                      ? Colors.white.withValues(alpha: 0.75)
                      : c.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
