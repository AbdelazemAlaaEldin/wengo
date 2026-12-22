import 'package:flutter/foundation.dart';

import 'ai_api.dart';
import 'ai_chat_store.dart';
import 'ai_models.dart';

/// Holds the state of one AI Guide session: the messages, the daily
/// counter, the current chatId, and whether the user hit today's limit.
///
/// Plain ChangeNotifier, so it works with ListenableBuilder and needs no state
/// management package.
class AiChatController extends ChangeNotifier {
  AiChatController({required this.api, AiChatStore? store, this.isGuest = false})
    : store = store ?? AiChatStore();

  final AiApi api;

  /// Guest is View only and cannot send messages.
  final bool isGuest;
  final AiChatStore store;

  final List<ChatMessage> messages = <ChatMessage>[];

  String? chatId;
  AiUsage usage = AiUsage.empty;
  bool sending = false;
  bool loadingChat = false;
  bool limitReached = false;

  bool get isEmpty => messages.isEmpty && !sending && !loadingChat;

  /// Sends one message. Adds the user bubble immediately, then the answer.
  Future<void> send(String raw) async {
    final String text = raw.trim();
    if (text.isEmpty || sending || isGuest) return;

    messages.add(ChatMessage(role: ChatRole.user, text: text));
    sending = true;
    notifyListeners();

    try {
      final AiChatResponse response = await api.sendMessage(
        text,
        chatId: chatId,
      );
      chatId = response.chatId.isEmpty ? chatId : response.chatId;
      usage = response.usage;
      limitReached = response.usage.remaining <= 0;
      messages.add(
        ChatMessage(
          role: ChatRole.assistant,
          text: response.reply,
          cards: response.cards,
        ),
      );
      await _remember(text, response.reply);
    } on DailyLimitException catch (error) {
      usage = error.usage;
      limitReached = true;
      messages.add(
        ChatMessage(
          role: ChatRole.assistant,
          text: error.message,
          isLimit: true,
        ),
      );
    } on AiApiException catch (error) {
      messages.add(
        ChatMessage(
          role: ChatRole.assistant,
          text: error.message,
          isError: true,
        ),
      );
    } finally {
      sending = false;
      notifyListeners();
    }
  }

  /// Opens an old conversation from the history screen.
  Future<void> loadChat(String id) async {
    chatId = id;
    messages.clear();
    limitReached = false;
    loadingChat = true;
    notifyListeners();
    try {
      final List<ChatMessage> history = await api.fetchChat(id);
      messages
        ..clear()
        ..addAll(history);
    } on AiApiException catch (error) {
      messages.add(
        ChatMessage(
          role: ChatRole.assistant,
          text: error.message,
          isError: true,
        ),
      );
    } finally {
      loadingChat = false;
      notifyListeners();
    }
  }

  /// Starts a new conversation without touching the old one.
  void newChat() {
    chatId = null;
    messages.clear();
    limitReached = false;
    notifyListeners();
  }

  Future<void> _remember(String question, String answer) async {
    final String id = chatId ?? '';
    if (id.isEmpty) return;
    await store.upsert(
      ChatSummary(
        chatId: id,
        title: question,
        snippet: answer.replaceAll('\n', ' '),
        lastUsedAt: DateTime.now(),
      ),
    );
  }

  @override
  void dispose() {
    api.dispose();
    super.dispose();
  }
}
