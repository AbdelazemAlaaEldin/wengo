import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// One row on the Chat history screen.
///
/// The backend has no "list my chats" endpoint yet (only GET /api/ai/chats/:id),
/// and AIChat documents have no title field. So the app keeps a small local
/// index: the first user message becomes the title and the last reply the
/// snippet. Swap this class for an API call the day the team adds the endpoint.
class ChatSummary {
  const ChatSummary({
    required this.chatId,
    required this.title,
    required this.snippet,
    required this.lastUsedAt,
  });

  final String chatId;
  final String title;
  final String snippet;
  final DateTime lastUsedAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'chatId': chatId,
    'title': title,
    'snippet': snippet,
    'lastUsedAt': lastUsedAt.toIso8601String(),
  };

  factory ChatSummary.fromJson(Map<String, dynamic> json) => ChatSummary(
    chatId: '${json['chatId'] ?? ''}',
    title: '${json['title'] ?? ''}',
    snippet: '${json['snippet'] ?? ''}',
    lastUsedAt:
        DateTime.tryParse('${json['lastUsedAt'] ?? ''}') ?? DateTime.now(),
  );
}

/// Local chat index, stored with shared_preferences (no extra setup, one
/// dependency in pubspec.yaml).
class AiChatStore {
  static const String _key = 'wengo_ai_chats_v1';

  Future<List<ChatSummary>> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> raw = prefs.getStringList(_key) ?? const <String>[];
    final List<ChatSummary> chats = <ChatSummary>[];
    for (final String item in raw) {
      try {
        final Object? decoded = jsonDecode(item);
        if (decoded is Map<String, dynamic>) {
          chats.add(ChatSummary.fromJson(decoded));
        }
      } catch (_) {
        // A corrupt row should never break the screen.
      }
    }
    chats.sort(
      (ChatSummary a, ChatSummary b) => b.lastUsedAt.compareTo(a.lastUsedAt),
    );
    return chats;
  }

  Future<void> upsert(ChatSummary summary) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<ChatSummary> chats = await load();
    chats.removeWhere((ChatSummary c) => c.chatId == summary.chatId);
    chats.insert(0, summary);
    final List<ChatSummary> kept = chats.take(50).toList(growable: false);
    await prefs.setStringList(
      _key,
      kept.map((ChatSummary c) => jsonEncode(c.toJson())).toList(),
    );
  }

  Future<void> remove(String chatId) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<ChatSummary> chats = await load();
    chats.removeWhere((ChatSummary c) => c.chatId == chatId);
    await prefs.setStringList(
      _key,
      chats.map((ChatSummary c) => jsonEncode(c.toJson())).toList(),
    );
  }

  Future<void> clear() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
