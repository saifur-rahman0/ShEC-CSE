import 'package:flutter/material.dart';

enum ChatRoomType { committee, general, problemSolving }

class ChatRoom {
  final String id;
  final String name;
  final String description;
  final ChatRoomType type;
  final String iconKey;
  final DateTime createdAt;

  ChatRoom({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
    required this.iconKey,
    required this.createdAt,
  });

  factory ChatRoom.fromJson(Map<String, dynamic> json) {
    ChatRoomType parsedType;
    switch (json['type']) {
      case 'committee':
        parsedType = ChatRoomType.committee;
        break;
      case 'problem_solving':
        parsedType = ChatRoomType.problemSolving;
        break;
      default:
        parsedType = ChatRoomType.general;
    }

    return ChatRoom(
      id: json['id'],
      name: json['name'],
      description: json['description'] ?? '',
      type: parsedType,
      iconKey: json['icon_key'] ?? 'groups',
      createdAt: DateTime.parse(json['created_at']).toLocal(),
    );
  }
}

class ChatMessage {
  final String id;
  final String roomId;
  final String senderId;
  final String senderName;
  final String? senderImage;
  final String text;
  final String? replyToId;
  final String? replyPreview;
  final String? imageUrl;
  final DateTime createdAt;
  final bool isMe;

  ChatMessage({
    required this.id,
    required this.roomId,
    required this.senderId,
    required this.senderName,
    this.senderImage,
    required this.text,
    this.replyToId,
    this.replyPreview,
    this.imageUrl,
    required this.createdAt,
    required this.isMe,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json, String currentUserId) {
    return ChatMessage(
      id: json['id'],
      roomId: json['room_id'],
      senderId: json['sender_id'],
      senderName: json['sender_name'] ?? 'Member',
      senderImage: json['sender_image'],
      text: json['text'] ?? '',
      replyToId: json['reply_to_id']?.toString(),
      replyPreview: json['reply_preview']?.toString(),
      imageUrl: json['image_url']?.toString(),
      createdAt: DateTime.parse(json['created_at']).toLocal(),
      isMe: json['sender_id'] == currentUserId,
    );
  }
}

// Global Notifiers
final ValueNotifier<List<ChatRoom>> chatRoomsList = ValueNotifier([]);
final ValueNotifier<bool> isLoadingChatRooms = ValueNotifier(false);
final ValueNotifier<Map<String, int>> chatRoomUnreadCounts = ValueNotifier({});
final ValueNotifier<Map<String, ChatMessage>> chatRoomLastMessages = ValueNotifier({});
final ValueNotifier<Set<String>> mutedChatRoomIds = ValueNotifier({});
