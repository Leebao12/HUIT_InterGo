import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/features/chat/chat_models.dart';

void main() {
  test('parses Conversation read state and unread count from the API view', () {
    final conversation = ConversationModel.fromJson({
      'id': '40000000-0000-4000-8000-000000000001',
      'candidateUserId': '10000000-0000-4000-8000-000000000001',
      'jobId': '30000000-0000-4000-8000-000000000001',
      'applicationId': null,
      'createdAt': '2026-10-07T00:00:00Z',
      'jobTitle': 'Software Intern',
      'companyName': 'InternGo Labs',
      'candidateName': 'Candidate Nguyễn',
      'isReadOnly': true,
      'unreadCount': 2,
    });

    expect(conversation.isReadOnly, isTrue);
    expect(conversation.unreadCount, 2);
    expect(conversation.applicationId, isNull);
  });

  test('parses message text, sender and timestamp from the chat contract', () {
    final message = ChatMessageModel.fromJson({
      'id': '50000000-0000-4000-8000-000000000001',
      'conversationId': '40000000-0000-4000-8000-000000000001',
      'senderUserId': '10000000-0000-4000-8000-000000000001',
      'text': 'Xin chào!',
      'createdAt': '2026-10-07T01:00:00Z',
    });

    expect(message.text, 'Xin chào!');
    expect(message.createdAt.toUtc(), DateTime.utc(2026, 10, 7, 1));
  });
}
