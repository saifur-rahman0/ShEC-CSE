import 'package:flutter_test/flutter_test.dart';
import 'package:ShEC_CSE/features/messenger/models/chat_state.dart';

void main() {
  test('ChatMessage.fromJson parses reply metadata, imageUrl, and isMe', () {
    final msg = ChatMessage.fromJson({
      'id': 'm1',
      'room_id': 'r1',
      'sender_id': 'u1',
      'sender_name': 'Alice',
      'text': 'Check this out!',
      'reply_to_id': 'm0',
      'reply_preview': 'Bob: Any updates?',
      'image_url': 'https://example.com/pic.webp',
      'created_at': '2026-12-07T04:00:00Z',
    }, 'u1');

    expect(msg.isMe, isTrue);
    expect(msg.replyToId, 'm0');
    expect(msg.replyPreview, 'Bob: Any updates?');
    expect(msg.imageUrl, 'https://example.com/pic.webp');
  });
}
