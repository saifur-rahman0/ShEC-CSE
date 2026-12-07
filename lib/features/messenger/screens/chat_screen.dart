import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ShEC_CSE/core/services/image_processing_service.dart';
import 'package:ShEC_CSE/core/utils/snackbar_utils.dart';
import '../../../backend/services/chat_service.dart';
import '../models/chat_state.dart';
import '../presentation/bloc/chat_bloc.dart';
import '../presentation/bloc/chat_event.dart';
import '../presentation/bloc/chat_state.dart';

class ChatScreen extends StatefulWidget {
  final String roomId;
  final String? groupName;
  final Color? themeColor;

  const ChatScreen({
    super.key,
    required this.roomId,
    this.groupName,
    this.themeColor,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  RealtimeChannel? _subscription;

  String? _groupName;
  Color? _themeColor;
  ChatMessage? _replyingTo;
  File? _pendingImage;
  bool _isUploadingImage = false;

  @override
  void initState() {
    super.initState();
    ChatService.activeRoomId = widget.roomId;

    // Clear unreads for this room on entry
    final currentUnreads = Map<String, int>.from(chatRoomUnreadCounts.value);
    currentUnreads[widget.roomId] = 0;
    chatRoomUnreadCounts.value = currentUnreads;

    _groupName = widget.groupName;
    _themeColor = widget.themeColor;

    if (_groupName == null || _themeColor == null) {
      _fetchRoomDetails();
    }

    context.read<ChatBloc>().add(FetchHistoryRequested(roomId: widget.roomId));
    _setupRealtime();
  }

  Future<void> _fetchRoomDetails() async {
    try {
      final response = await Supabase.instance.client
          .from('chat_rooms')
          .select()
          .eq('id', widget.roomId)
          .single();

      final room = ChatRoom.fromJson(response);

      Color color = Colors.blue;
      if (!mounted) return;
      final colors = Theme.of(context).colorScheme;
      switch (room.type) {
        case ChatRoomType.committee:
          color = Colors.red;
          break;
        case ChatRoomType.problemSolving:
          color = Colors.indigo;
          break;
        default:
          color = colors.primary;
      }

      setState(() {
        _groupName = room.name;
        _themeColor = color;
      });
    } catch (e) {
      debugPrint('Error fetching room details: $e');
      if (mounted) {
        setState(() {
          _groupName = _groupName ?? 'Group';
          _themeColor = _themeColor ?? Colors.blue;
        });
      }
    }
  }

  void _setupRealtime() {
    _subscription = ChatService.subscribeToRoom(widget.roomId, (newMessage) {
      if (mounted) {
        context.read<ChatBloc>().add(ReceiveMessageRequested(message: newMessage));
      }
    });
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    ChatService.activeRoomId = null;
    if (_subscription != null) {
      Supabase.instance.client.removeChannel(_subscription!);
    }
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _pickChatImage() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;

      final processed = await ImageProcessingService.processAndConvert(File(picked.path));
      if (!mounted) return;
      setState(() {
        _pendingImage = processed ?? File(picked.path);
      });
    } catch (e) {
      if (mounted) {
        SnackBarUtils.showError(context, 'Failed to pick image: $e');
      }
    }
  }

  Future<void> _handleSendMessage() async {
    final text = _messageController.text.trim();
    if ((text.isEmpty && _pendingImage == null) || _isUploadingImage) return;

    final replyMsg = _replyingTo;
    final imageFile = _pendingImage;

    String? imageUrl;
    if (imageFile != null) {
      setState(() => _isUploadingImage = true);
      try {
        imageUrl = await ChatService.uploadChatImage(imageFile);
        if (imageUrl == null) {
          if (mounted) {
            SnackBarUtils.showError(context, 'Failed to upload image. Check connection.');
            setState(() => _isUploadingImage = false);
          }
          return;
        }
      } catch (e) {
        if (mounted) {
          SnackBarUtils.showError(context, 'Image upload failed: $e');
          setState(() => _isUploadingImage = false);
        }
        return;
      }
    }

    if (!mounted) return;
    final replySnippet = replyMsg == null
        ? null
        : '${replyMsg.isMe ? 'You' : replyMsg.senderName}: ${replyMsg.text.isNotEmpty ? replyMsg.text : '[Image]'}';

    _messageController.clear();
    setState(() {
      _replyingTo = null;
      _pendingImage = null;
      _isUploadingImage = false;
    });

    context.read<ChatBloc>().add(
          SendMessageRequested(
            roomId: widget.roomId,
            text: text,
            replyToId: replyMsg?.id,
            replyPreview: replySnippet,
            imageUrl: imageUrl,
          ),
        );
  }

  void _showImageViewer(String url) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              child: Image.network(url, fit: BoxFit.contain),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: _themeColor ?? colors.primary,
        titleSpacing: 0,
        title: Row(
          children: [
            const CircleAvatar(
              backgroundColor: Colors.white24,
              radius: 20,
              child: Icon(Icons.group, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _groupName ?? 'Loading...',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Long-press a message to reply',
                    style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.8)),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ValueListenableBuilder<Set<String>>(
            valueListenable: mutedChatRoomIds,
            builder: (context, mutedSet, _) {
              final isMuted = mutedSet.contains(widget.roomId);
              return IconButton(
                tooltip: isMuted ? 'Unmute notifications' : 'Mute notifications',
                icon: Icon(
                  isMuted ? Icons.notifications_off_rounded : Icons.notifications_active_outlined,
                  color: Colors.white,
                ),
                onPressed: () async {
                  await ChatService.toggleRoomMute(widget.roomId);
                  if (context.mounted) {
                    SnackBarUtils.showInfo(
                      context,
                      isMuted ? 'Room notifications unmuted' : 'Room notifications muted',
                    );
                  }
                },
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: BlocConsumer<ChatBloc, ChatState>(
              listener: (context, state) {
                if (state is ChatHistoryLoaded) {
                  _scrollToBottom();
                } else if (state is ChatError) {
                  SnackBarUtils.showError(context, state.message);
                }
              },
              builder: (context, state) {
                if (state is ChatHistoryLoading) {
                  return const Center(child: CircularProgressIndicator());
                }

                List<ChatMessage> messages = [];
                if (state is ChatHistoryLoaded) {
                  messages = state.messages;
                }

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16.0),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    return GestureDetector(
                      onLongPress: () => setState(() => _replyingTo = msg),
                      child: msg.isMe
                          ? _buildSentMessage(context: context, msg: msg)
                          : _buildReceivedMessage(context: context, msg: msg),
                    );
                  },
                );
              },
            ),
          ),
          _buildReplyAndImageBar(colors),
          _buildMessageInput(context, colors),
        ],
      ),
    );
  }

  Widget _buildReplyPreviewBubble(String replyText, {required bool isMe, required ColorScheme colors}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isMe
            ? Colors.white.withValues(alpha: 0.16)
            : colors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border(
          left: BorderSide(
            color: isMe ? Colors.white70 : colors.primary,
            width: 3,
          ),
        ),
      ),
      child: Text(
        replyText,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11.5,
          color: isMe ? Colors.white.withValues(alpha: 0.9) : colors.onSurface.withValues(alpha: 0.75),
        ),
      ),
    );
  }

  Widget _buildReceivedMessage({required BuildContext context, required ChatMessage msg}) {
    final colors = Theme.of(context).colorScheme;
    final time = DateFormat('h:mm a').format(msg.createdAt);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0, right: 40.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundImage: (msg.senderImage != null && msg.senderImage!.isNotEmpty)
                ? NetworkImage(msg.senderImage!)
                : null,
            child: (msg.senderImage == null || msg.senderImage!.isEmpty)
                ? const Icon(Icons.person, size: 16)
                : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  msg.senderName,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurface.withValues(alpha: 0.6),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainer,
                    borderRadius: const BorderRadius.only(
                      topRight: Radius.circular(16),
                      bottomLeft: Radius.circular(16),
                      bottomRight: Radius.circular(16),
                    ),
                    border: Border.all(color: colors.outline.withValues(alpha: 0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (msg.replyPreview != null && msg.replyPreview!.isNotEmpty)
                        _buildReplyPreviewBubble(msg.replyPreview!, isMe: false, colors: colors),
                      if (msg.imageUrl != null && msg.imageUrl!.isNotEmpty)
                        Padding(
                          padding: EdgeInsets.only(bottom: msg.text.isNotEmpty ? 8 : 0),
                          child: GestureDetector(
                            onTap: () => _showImageViewer(msg.imageUrl!),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.network(
                                msg.imageUrl!,
                                height: 180,
                                width: 220,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                      if (msg.text.isNotEmpty)
                        Text(msg.text, style: TextStyle(color: colors.onSurface, fontSize: 14)),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(time, style: TextStyle(fontSize: 10, color: colors.onSurface.withValues(alpha: 0.4))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSentMessage({required BuildContext context, required ChatMessage msg}) {
    final colors = Theme.of(context).colorScheme;
    final time = DateFormat('h:mm a').format(msg.createdAt);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0, left: 40.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: _themeColor ?? colors.primary,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                bottomLeft: Radius.circular(16),
                bottomRight: Radius.circular(16),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (msg.replyPreview != null && msg.replyPreview!.isNotEmpty)
                  _buildReplyPreviewBubble(msg.replyPreview!, isMe: true, colors: colors),
                if (msg.imageUrl != null && msg.imageUrl!.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.only(bottom: msg.text.isNotEmpty ? 8 : 0),
                    child: GestureDetector(
                      onTap: () => _showImageViewer(msg.imageUrl!),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          msg.imageUrl!,
                          height: 180,
                          width: 220,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                if (msg.text.isNotEmpty)
                  Text(msg.text, style: const TextStyle(color: Colors.white, fontSize: 14)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(time, style: TextStyle(fontSize: 10, color: colors.onSurface.withValues(alpha: 0.4))),
        ],
      ),
    );
  }

  Widget _buildReplyAndImageBar(ColorScheme colors) {
    if (_replyingTo == null && _pendingImage == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.6),
        border: Border(top: BorderSide(color: colors.outline.withValues(alpha: 0.15))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_replyingTo != null)
            Row(
              children: [
                Icon(Icons.reply_rounded, size: 18, color: colors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Replying to ${_replyingTo!.isMe ? 'yourself' : _replyingTo!.senderName}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: colors.primary,
                        ),
                      ),
                      Text(
                        _replyingTo!.text.isNotEmpty ? _replyingTo!.text : '[Image]',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: colors.onSurface.withValues(alpha: 0.7)),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(() => _replyingTo = null),
                ),
              ],
            ),
          if (_pendingImage != null)
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(_pendingImage!, height: 48, width: 48, fit: BoxFit.cover),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('Image attached (WebP optimized)', style: TextStyle(fontSize: 12)),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(() => _pendingImage = null),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildMessageInput(BuildContext context, ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outline.withValues(alpha: 0.1))),
      ),
      child: SafeArea(
        child: Row(
          children: [
            IconButton(
              tooltip: 'Attach image',
              icon: Icon(Icons.image_outlined, color: colors.primary),
              onPressed: _isUploadingImage ? null : _pickChatImage,
            ),
            Expanded(
              child: TextField(
                controller: _messageController,
                onSubmitted: (_) => _handleSendMessage(),
                decoration: InputDecoration(
                  hintText: 'Type a message...',
                  hintStyle: TextStyle(color: colors.onSurface.withValues(alpha: 0.4)),
                  filled: true,
                  fillColor: colors.surface,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            CircleAvatar(
              backgroundColor: _themeColor ?? colors.primary,
              radius: 22,
              child: _isUploadingImage
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : IconButton(
                      icon: const Icon(Icons.send, color: Colors.white, size: 19),
                      onPressed: _handleSendMessage,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
