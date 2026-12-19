import '../../core/network/api_client.dart';
import 'chat_models.dart';

class ChatRepository {
  const ChatRepository(this._api);

  final ApiClient _api;

  Future<List<ConversationModel>> conversations({
    required String token,
    int page = 1,
  }) async {
    final result = await _api.getList(
      'v1/conversations',
      idToken: token,
      queryParameters: {'page': page, 'pageSize': 20},
    );
    return result.items.map(ConversationModel.fromJson).toList(growable: false);
  }

  Future<ConversationModel?> conversationForJob({
    required String token,
    required String jobId,
  }) async {
    try {
      return ConversationModel.fromJson(
        await _api.getObject('v1/jobs/$jobId/conversation', idToken: token),
      );
    } on ApiFailure catch (failure) {
      if (failure.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<ConversationModel> conversationById({
    required String token,
    required String conversationId,
  }) async => ConversationModel.fromJson(
    await _api.getObject('v1/conversations/$conversationId', idToken: token),
  );

  Future<ChatMessagePage> messages({
    required String token,
    required String conversationId,
    String? cursor,
  }) async {
    final queryParameters = <String, Object?>{'limit': 50};
    if (cursor != null) queryParameters['cursor'] = cursor;
    final result = await _api.getList(
      'v1/conversations/$conversationId/messages',
      idToken: token,
      queryParameters: queryParameters,
    );
    return ChatMessagePage.fromApi(items: result.items, meta: result.meta);
  }

  Future<ChatMessageModel> sendToJob({
    required String token,
    required String jobId,
    required String text,
    required String idempotencyKey,
    String? replyToMessageId,
  }) async => ChatMessageModel.fromJson(
    await _api.postObject(
      'v1/jobs/$jobId/messages',
      idToken: token,
      body: {
        'text': text,
        'replyToMessageId': ?replyToMessageId,
      },
      headers: {'Idempotency-Key': idempotencyKey},
    ),
  );

  Future<ChatMessageModel> sendToConversation({
    required String token,
    required String conversationId,
    required String text,
    required String idempotencyKey,
    String? replyToMessageId,
  }) async => ChatMessageModel.fromJson(
    await _api.postObject(
      'v1/conversations/$conversationId/messages',
      idToken: token,
      body: {
        'text': text,
        'replyToMessageId': ?replyToMessageId,
      },
      headers: {'Idempotency-Key': idempotencyKey},
    ),
  );

  Future<ChatMessageModel> recallMessage({
    required String token,
    required String conversationId,
    required String messageId,
  }) async => ChatMessageModel.fromJson(
    await _api.postObject(
      'v1/conversations/$conversationId/messages/$messageId/recall',
      idToken: token,
      body: const {},
    ),
  );

  Future<void> deleteMessageForMe({
    required String token,
    required String conversationId,
    required String messageId,
  }) => _api.deleteEmpty(
    'v1/conversations/$conversationId/messages/$messageId',
    idToken: token,
  );

  Future<void> markRead({
    required String token,
    required String conversationId,
    required String lastReadMessageId,
  }) => _api.postEmpty(
    'v1/conversations/$conversationId/read',
    idToken: token,
    body: {'lastReadMessageId': lastReadMessageId},
  );
}
