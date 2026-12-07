import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'ai_models.dart';

/// The base URL that works out of the box on every target:
///   Flutter web (flutter run -d chrome) .... http://localhost:3000
///   iOS simulator, desktop ................. http://localhost:3000
///   Android emulator ...................... http://10.0.2.2:3000
/// A real phone needs the computer's LAN IP: pass it at run time with
///   flutter run --dart-define=AI_BASE_URL=http://192.168.1.20:3000
String defaultAiBaseUrl() {
  const String override = String.fromEnvironment('AI_BASE_URL');
  if (override.isNotEmpty) return override;
  if (kIsWeb) return 'http://localhost:3000';
  if (defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:3000';
  }
  return 'http://localhost:3000';
}

/// Talks to the Wengo AI Assistant backend (Node + Express + MongoDB).
///
/// Two endpoints, both already implemented in the backend:
///   POST /api/ai/chat        { message, chatId? } -> { chatId, reply, cards, usage }
///   GET  /api/ai/chats/:id   -> { chatId, startedAt, lastUsedAt, messages }
///
/// Every request carries the signed-in user id in the `x-user-id` header,
/// which is what the backend's auth middleware reads.
class AiApi {
  AiApi({required this.baseUrl, required this.userId, http.Client? client})
    : _client = client ?? http.Client();

  final String baseUrl;
  final String userId;
  final http.Client _client;

  /// Gemini can take a few seconds; the backend itself gives up at 30 s.
  static const Duration _timeout = Duration(seconds: 60);

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Map<String, String> get _headers => <String, String>{
    'content-type': 'application/json',
    'x-user-id': userId,
  };

  Future<AiChatResponse> sendMessage(String message, {String? chatId}) async {
    final Map<String, dynamic> body = <String, dynamic>{'message': message};
    if (chatId != null && chatId.isNotEmpty) body['chatId'] = chatId;

    final http.Response response = await _post('/api/ai/chat', body);
    final Map<String, dynamic> data = _decode(response);

    if (response.statusCode == 200) {
      return AiChatResponse.fromJson(data);
    }
    if (response.statusCode == 429) {
      throw DailyLimitException(
        AiUsage.fromJson(data['usage'] as Map<String, dynamic>?),
        '${data['message'] ?? 'You reached the daily limit.'}',
      );
    }
    throw AiApiException(
      response.statusCode,
      '${data['error'] ?? 'http_${response.statusCode}'}',
      '${data['message'] ?? response.reasonPhrase ?? 'Request failed.'}',
    );
  }

  /// The stored conversation, used when the user opens an old chat.
  /// Messages come back as text only: the backend stores the words, not the
  /// cards, so an old answer opens without its cards.
  Future<List<ChatMessage>> fetchChat(String chatId) async {
    final http.Response response = await _get('/api/ai/chats/$chatId');
    final Map<String, dynamic> data = _decode(response);
    if (response.statusCode != 200) {
      throw AiApiException(
        response.statusCode,
        '${data['error'] ?? 'http_${response.statusCode}'}',
        '${data['message'] ?? 'Could not open that chat.'}',
      );
    }

    final List<dynamic> raw = data['messages'] as List<dynamic>? ?? <dynamic>[];
    return raw
        .whereType<Map<dynamic, dynamic>>()
        .map((Map<dynamic, dynamic> m) {
          final Map<String, dynamic> message = Map<String, dynamic>.from(m);
          final String sender = '${message['sender'] ?? ''}'.toUpperCase();
          return ChatMessage(
            role: sender == 'USER' ? ChatRole.user : ChatRole.assistant,
            text: '${message['text'] ?? ''}',
          );
        })
        .toList(growable: false);
  }

  Future<http.Response> _get(String path) async {
    try {
      return await _client.get(_uri(path), headers: _headers).timeout(_timeout);
    } on TimeoutException {
      throw AiApiException(0, 'timeout', 'The server did not answer in time.');
    } catch (_) {
      throw AiApiException(
        0,
        'network',
        'Cannot reach the server at $baseUrl.',
      );
    }
  }

  Future<http.Response> _post(String path, Map<String, dynamic> body) async {
    try {
      return await _client
          .post(_uri(path), headers: _headers, body: jsonEncode(body))
          .timeout(_timeout);
    } on TimeoutException {
      throw AiApiException(
        0,
        'timeout',
        'The assistant took too long to answer.',
      );
    } catch (_) {
      throw AiApiException(
        0,
        'network',
        'Cannot reach the server at $baseUrl.',
      );
    }
  }

  Map<String, dynamic> _decode(http.Response response) {
    if (response.body.isEmpty) return <String, dynamic>{};
    try {
      final Object? decoded = jsonDecode(response.body);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  void dispose() => _client.close();
}
