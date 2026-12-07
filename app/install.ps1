# =====================================================================
#  Wengo AI Assistant - installs the chat screens into this Flutter project
#
#  Put this file in the project folder (the one with pubspec.yaml),
#  rename it to install.ps1, then run:
#
#     powershell -ExecutionPolicy Bypass -File .\install.ps1
#
#  It writes 14 Dart files, creates lib\ai and lib\ai\widgets, and keeps a
#  copy of your current lib\main.dart as lib\main.dart.backup.
#  It only writes files: nothing is deleted and nothing is installed.
# =====================================================================

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot

if (-not (Test-Path (Join-Path $root 'pubspec.yaml'))) {
    Write-Host ""
    Write-Host "This file has to sit in the Flutter project folder." -ForegroundColor Red
    Write-Host "Move it to C:\wengo_app, rename it to install.ps1, and run it again."
    exit 1
}

$aiDir = Join-Path $root 'lib\ai'
$widgetsDir = Join-Path $aiDir 'widgets'
New-Item -ItemType Directory -Force -Path $aiDir | Out-Null
New-Item -ItemType Directory -Force -Path $widgetsDir | Out-Null

# Save the entry point that is there now, before it gets replaced.
$mainPath = Join-Path $root 'lib\main.dart'
$backup = Join-Path $root 'lib\main.dart.backup'
if ((Test-Path $mainPath) -and -not (Test-Path $backup)) {
    Copy-Item -Path $mainPath -Destination $backup -Force
    Write-Host "  saved your current lib\main.dart as lib\main.dart.backup"
}

# UTF-8 without BOM and with plain LF line endings, so the Dart files stay clean.
$utf8 = New-Object System.Text.UTF8Encoding($false)
$written = @()

function Write-Dart {
    param([string]$Path, [string]$Content)
    $text = $Content.Replace("`r`n", "`n")
    [System.IO.File]::WriteAllText($Path, $text + "`n", $utf8)
    $lines = ($text -split "`n").Count
    $short = $Path.Substring($root.Length).TrimStart('\')
    $script:written += $short
    Write-Host ("  wrote " + $short + "  (" + $lines + " lines)")
}

Write-Host ""
Write-Host "Writing the AI Assistant screens into $root" -ForegroundColor Cyan

Write-Dart -Path (Join-Path $aiDir 'wengo_theme.dart') -Content @'
import 'package:flutter/material.dart';

/// Wengo brand colours, taken from the app's existing screens: red and navy
/// on cream. Light theme only.
class WengoColors {
  const WengoColors._();

  static const Color cream = Color(0xFFFBF4E8);
  static const Color creamDeep = Color(0xFFF2E5CF);
  static const Color line = Color(0xFFEBDCC3);
  static const Color navy = Color(0xFF12203C);
  static const Color red = Color(0xFFC8102E);
  static const Color redSoft = Color(0xFFFBEBEB);
  static const Color redLine = Color(0xFFF0CFD2);
  static const Color muted = Color(0xFF79819A);
  static const Color ink = Color(0xFF1B2436);
  static const Color chipBg = Color(0xFFF6EEDF);
  static const Color chipLine = Color(0xFFEFE2C9);
  static const Color kidBg = Color(0xFFEAF3E8);
  static const Color kidInk = Color(0xFF2E6B3A);
  static const Color pillBg = Color(0xFFFBF0DA);
  static const Color pillInk = Color(0xFF8A5A12);
}

/// Wrap your app (or the AI screens) with this theme, or copy the colours into
/// your own theme. Nothing here depends on a custom font: the app can swap in
/// its own fontFamily later.
ThemeData wengoLightTheme() {
  final ThemeData base = ThemeData.light(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: WengoColors.cream,
    colorScheme: base.colorScheme.copyWith(
      primary: WengoColors.red,
      secondary: WengoColors.navy,
      surface: WengoColors.cream,
      onPrimary: Colors.white,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: WengoColors.ink,
      displayColor: WengoColors.navy,
    ),
  );
}
'@

Write-Dart -Path (Join-Path $aiDir 'ai_models.dart') -Content @'
/// Data the AI Assistant screens use. Every field below comes from the
/// backend response of POST /api/ai/chat; nothing is invented here.

/// One outing as the backend returns it in `cards[]`.
class OutingCard {
  const OutingCard({
    required this.postId,
    required this.title,
    required this.placeName,
    required this.city,
    required this.costPerPerson,
    required this.totalCost,
    required this.numberOfPeople,
    required this.vibes,
    required this.visitorsAverageRating,
    required this.ratingsCount,
    required this.authorRating,
    required this.isKidFriendly,
    required this.coverPhotoUrl,
  });

  final String postId;
  final String title;
  final String placeName;
  final String? city;
  final int costPerPerson;
  final int totalCost;
  final int numberOfPeople;
  final List<String> vibes;
  final int visitorsAverageRating;
  final int ratingsCount;
  final int authorRating;
  final bool isKidFriendly;

  /// Null when the outing has no photo yet (the seeded test data has none).
  final String? coverPhotoUrl;

  factory OutingCard.fromJson(Map<String, dynamic> json) {
    int asInt(Object? value) {
      if (value is num) return value.round();
      return int.tryParse('$value') ?? 0;
    }

    final Object? cover = json['coverPhotoUrl'];
    final String? coverUrl = cover is String && cover.trim().isNotEmpty
        ? cover.trim()
        : null;
    final Object? city = json['city'];
    final List<String> vibes = (json['vibes'] as List<dynamic>? ?? <dynamic>[])
        .map((Object? v) => '$v')
        .toList(growable: false);

    return OutingCard(
      postId: '${json['postId'] ?? ''}',
      title: '${json['title'] ?? ''}',
      placeName: '${json['placeName'] ?? ''}',
      city: city == null ? null : '$city',
      costPerPerson: asInt(json['costPerPerson']),
      totalCost: asInt(json['totalCost']),
      numberOfPeople: asInt(json['numberOfPeople']),
      vibes: vibes,
      visitorsAverageRating: asInt(json['visitorsAverageRating']),
      ratingsCount: asInt(json['ratingsCount']),
      authorRating: asInt(json['authorRating']),
      isKidFriendly: json['isKidFriendly'] == true,
      coverPhotoUrl: coverUrl,
    );
  }
}

/// The daily counter: how many messages the user has used today.
class AiUsage {
  const AiUsage({
    required this.used,
    required this.limit,
    required this.remaining,
  });

  final int used;
  final int limit;
  final int remaining;

  static const AiUsage empty = AiUsage(used: 0, limit: 30, remaining: 30);

  factory AiUsage.fromJson(Map<String, dynamic>? json) {
    if (json == null) return AiUsage.empty;
    int asInt(Object? value, int fallback) {
      if (value is num) return value.round();
      return int.tryParse('$value') ?? fallback;
    }

    final int limit = asInt(json['limit'], 30);
    final int used = asInt(json['used'], 0);
    final int remaining = asInt(json['remaining'], limit - used);
    return AiUsage(
      used: used,
      limit: limit,
      remaining: remaining < 0 ? 0 : remaining,
    );
  }
}

enum ChatRole { user, assistant }

/// One bubble in the conversation.
class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.text,
    this.cards = const <OutingCard>[],
    this.isLimit = false,
    this.isError = false,
  });

  final ChatRole role;
  final String text;
  final List<OutingCard> cards;

  /// True for the daily-limit bubble, which is tinted like the reference app.
  final bool isLimit;

  /// True when the text is a client-side error, not something the assistant said.
  final bool isError;
}

/// A successful answer from POST /api/ai/chat.
class AiChatResponse {
  const AiChatResponse({
    required this.chatId,
    required this.reply,
    required this.cards,
    required this.usage,
  });

  final String chatId;
  final String reply;
  final List<OutingCard> cards;
  final AiUsage usage;

  factory AiChatResponse.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawCards =
        json['cards'] as List<dynamic>? ?? <dynamic>[];
    return AiChatResponse(
      chatId: '${json['chatId'] ?? ''}',
      reply: '${json['reply'] ?? ''}',
      cards: rawCards
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (Map<dynamic, dynamic> e) =>
                OutingCard.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(growable: false),
      usage: AiUsage.fromJson(json['usage'] as Map<String, dynamic>?),
    );
  }
}

/// Any non-200 answer from the backend, in a shape the UI can show.
class AiApiException implements Exception {
  AiApiException(this.statusCode, this.code, this.message);

  final int statusCode;
  final String code;
  final String message;

  @override
  String toString() => 'AiApiException($statusCode, $code): $message';
}

/// HTTP 429: the user used all 30 messages for today.
class DailyLimitException extends AiApiException {
  DailyLimitException(this.usage, String message)
    : super(429, 'daily_limit_reached', message);

  final AiUsage usage;
}
'@

Write-Dart -Path (Join-Path $aiDir 'ai_api.dart') -Content @'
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
'@

Write-Dart -Path (Join-Path $aiDir 'ai_chat_store.dart') -Content @'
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
'@

Write-Dart -Path (Join-Path $aiDir 'ai_chat_controller.dart') -Content @'
import 'package:flutter/foundation.dart';

import 'ai_api.dart';
import 'ai_chat_store.dart';
import 'ai_models.dart';

/// Holds the state of one AI Assistant session: the messages, the daily
/// counter, the current chatId, and whether the user hit today's limit.
///
/// Plain ChangeNotifier, so it works with ListenableBuilder and needs no state
/// management package.
class AiChatController extends ChangeNotifier {
  AiChatController({required this.api, AiChatStore? store})
    : store = store ?? AiChatStore();

  final AiApi api;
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
    if (text.isEmpty || sending) return;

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
'@

Write-Dart -Path (Join-Path $aiDir 'ai_chat_screen.dart') -Content @'
import 'package:flutter/material.dart';

import 'ai_api.dart';
import 'ai_chat_controller.dart';
import 'ai_models.dart';
import 'chat_history_screen.dart';
import 'place_detail_screen.dart';
import 'wengo_theme.dart';
import 'widgets/message_bubble.dart';
import 'widgets/suggestion_list.dart';
import 'widgets/wengo_mascot.dart';

/// The AI Assistant screen. One screen covers the three states:
///   - empty: greeting, TRY ASKING list, composer
///   - conversation: bubbles and outing cards
///   - limit: the daily-limit bubble and a locked composer
///
/// Usage:
///   AiChatScreen(api: AiApi(baseUrl: 'http://10.0.2.2:3000', userId: userId))
class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key, required this.api});

  final AiApi api;

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  late final AiChatController _controller;
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _controller = AiChatController(api: widget.api);
    _controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send(String text) async {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _input.clear();
    await _controller.send(trimmed);
  }

  Future<void> _openHistory() async {
    final String? result = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => ChatHistoryScreen(store: _controller.store),
      ),
    );
    if (!mounted || result == null) return;
    if (result == ChatHistoryScreen.newChatResult) {
      _controller.newChat();
    } else {
      await _controller.loadChat(result);
    }
  }

  Future<void> _openDetail(OutingCard card) async {
    final String? question = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => PlaceDetailScreen(card: card)),
    );
    if (!mounted || question == null) return;
    await _send(question);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WengoColors.cream,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _Header(usage: _controller.usage, onHistory: _openHistory),
            Expanded(
              child: _controller.isEmpty
                  ? _EmptyState(onPick: _send)
                  : _Conversation(
                      scroll: _scroll,
                      messages: _controller.messages,
                      sending: _controller.sending,
                      onCardTap: _openDetail,
                    ),
            ),
            _Composer(
              input: _input,
              sending: _controller.sending,
              limitReached: _controller.limitReached,
              onSend: _send,
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.usage, required this.onHistory});

  final AiUsage usage;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    final bool noneLeft = usage.remaining <= 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      decoration: const BoxDecoration(
        color: WengoColors.cream,
        border: Border(bottom: BorderSide(color: Color(0x99EBDCC3))),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: WengoColors.line),
            ),
            alignment: Alignment.center,
            child: const WengoMascot(size: 30),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'AI Assistant',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: WengoColors.navy,
                  ),
                ),
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      const TextSpan(
                        text: 'Ask about places, costs and plans · ',
                      ),
                      TextSpan(
                        text: '${usage.remaining}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: noneLeft ? WengoColors.red : WengoColors.navy,
                        ),
                      ),
                      const TextSpan(text: ' left today'),
                    ],
                  ),
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: WengoColors.muted,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onHistory,
            icon: const Icon(Icons.schedule, size: 20),
            color: WengoColors.navy,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              side: const BorderSide(color: WengoColors.line),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onPick});

  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        children: <Widget>[
          const WengoMascot(size: 124, waving: true),
          const SizedBox(height: 10),
          const Text(
            "Hi, I'm your AI Assistant",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: WengoColors.navy,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'I can help you find an outing that fits you, plan a full day, '
            'and answer questions about any place in Alexandria or Beni Suef.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: Color(0xFF5E6679),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: <Widget>[
              const Text(
                'TRY ASKING',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 0.9,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF8A8F9E),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(height: 1, color: const Color(0x99D6C5A6)),
              ),
            ],
          ),
          SuggestionList(onSelected: (AiSuggestion s) => onPick(s.prompt)),
        ],
      ),
    );
  }
}

class _Conversation extends StatelessWidget {
  const _Conversation({
    required this.scroll,
    required this.messages,
    required this.sending,
    required this.onCardTap,
  });

  final ScrollController scroll;
  final List<ChatMessage> messages;
  final bool sending;
  final ValueChanged<OutingCard> onCardTap;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      controller: scroll,
      padding: const EdgeInsets.all(16),
      itemCount: messages.length + (sending ? 1 : 0),
      separatorBuilder: (BuildContext context, int index) =>
          const SizedBox(height: 11),
      itemBuilder: (BuildContext context, int index) {
        if (index >= messages.length) return const _TypingBubble();
        return MessageBubble(message: messages[index], onCardTap: onCardTap);
      },
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: WengoColors.line),
          ),
          alignment: Alignment.center,
          child: const WengoMascot(size: 22),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: WengoColors.line),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Text(
            'Writing…',
            style: TextStyle(fontSize: 13, color: WengoColors.muted),
          ),
        ),
      ],
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.input,
    required this.sending,
    required this.limitReached,
    required this.onSend,
  });

  final TextEditingController input;
  final bool sending;
  final bool limitReached;
  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) {
    final bool enabled = !limitReached;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      decoration: const BoxDecoration(
        color: WengoColors.cream,
        border: Border(top: BorderSide(color: Color(0xB3EBDCC3))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          IconButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Sending photos to the assistant is not '
                    'available in the backend yet.',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.add, size: 20),
            color: WengoColors.red,
            style: IconButton.styleFrom(
              side: const BorderSide(color: WengoColors.red, width: 1.6),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 46),
              decoration: BoxDecoration(
                color: enabled ? Colors.white : const Color(0xFFF2ECE0),
                borderRadius: BorderRadius.circular(23),
                border: Border.all(
                  color: enabled ? WengoColors.line : const Color(0xFFE2D6BF),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: TextField(
                controller: input,
                enabled: enabled,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: enabled ? onSend : null,
                style: const TextStyle(fontSize: 13, color: WengoColors.ink),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  hintText: limitReached
                      ? 'Daily limit reached'
                      : 'Ask me anything…',
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF9AA1B2),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: enabled && !sending ? () => onSend(input.text) : null,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: enabled ? WengoColors.red : const Color(0xFFDCCFB8),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_upward,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
'@

Write-Dart -Path (Join-Path $aiDir 'place_detail_screen.dart') -Content @'
import 'package:flutter/material.dart';

import 'ai_models.dart';
import 'wengo_theme.dart';

/// One outing, opened from a card in the chat.
///
/// Everything shown here is a field of the card the backend returned. The card
/// has no description and no opening hours, so the screen shows the outing's
/// own title, its vibes, the rating, the cost per person and the total. When
/// the team adds GET /api/outings/:postId, load `description` and `review` and
/// drop them under the place name.
///
/// The screen pops with a question for the assistant ("Tell me more about …"),
/// which the chat screen sends as a normal message.
class PlaceDetailScreen extends StatelessWidget {
  const PlaceDetailScreen({super.key, required this.card});

  final OutingCard card;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WengoColors.cream,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _TopBar(onBack: () => Navigator.of(context).pop()),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _Photo(card: card),
                    const SizedBox(height: 12),
                    _Sheet(card: card),
                    const SizedBox(height: 14),
                    _PrimaryButton(
                      label: 'See outings nearby',
                      onTap: () =>
                          Navigator.of(context)
                              .pop('Show me outings near ${card.placeName}'),
                    ),
                    const SizedBox(height: 9),
                    _OutlineButton(
                      label: 'Ask about this place',
                      onTap: () =>
                          Navigator.of(context)
                              .pop('Tell me more about ${card.placeName}'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: onBack,
            child: Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: WengoColors.red,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.chevron_left,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
          const Expanded(
            child: Text(
              'Outing',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: WengoColors.navy,
              ),
            ),
          ),
          const SizedBox(width: 34),
        ],
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.card});

  final OutingCard card;

  @override
  Widget build(BuildContext context) {
    final String? url = card.coverPhotoUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: 246,
        width: double.infinity,
        child: url == null
            ? _PhotoFallback(letter: _letter(card.placeName))
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (
                  BuildContext context,
                  Object error,
                  StackTrace? stack,
                ) => _PhotoFallback(letter: _letter(card.placeName)),
              ),
      ),
    );
  }

  static String _letter(String value) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty) return '?';
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }
}

class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback({required this.letter});

  final String letter;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFF5EAD6), Color(0xFFEADCC0)],
        ),
      ),
      child: Center(
        child: Text(
          letter,
          style: const TextStyle(
            fontSize: 54,
            fontWeight: FontWeight.w700,
            color: Color(0x5212203C),
          ),
        ),
      ),
    );
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.card});

  final OutingCard card;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WengoColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: WengoColors.pillBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(
                  Icons.star_rounded,
                  size: 14,
                  color: WengoColors.pillInk,
                ),
                const SizedBox(width: 3),
                Text(
                  '${card.visitorsAverageRating.toStringAsFixed(1)} · '
                  '${card.ratingsCount} ratings',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: WengoColors.pillInk,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          Text(
            card.placeName,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: WengoColors.navy,
            ),
          ),
          const SizedBox(height: 5),
          Row(
            children: <Widget>[
              const Icon(
                Icons.place_outlined,
                size: 14,
                color: WengoColors.muted,
              ),
              const SizedBox(width: 4),
              Text(
                card.city ?? '',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: WengoColors.muted,
                ),
              ),
            ],
          ),
          if (card.title.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              card.title,
              style: const TextStyle(
                fontSize: 12,
                height: 1.5,
                color: Color(0xFF4E5668),
              ),
            ),
          ],
          if (card.vibes.isNotEmpty || card.isKidFriendly) ...<Widget>[
            const SizedBox(height: 11),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final String vibe in card.vibes) _Chip(label: vibe),
                if (card.isKidFriendly)
                  const _Chip(label: 'Kid-friendly', kid: true),
              ],
            ),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0xFFEBDCC3)),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Text(
                '${card.costPerPerson} EGP',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: WengoColors.red,
                ),
              ),
              const SizedBox(width: 4),
              const Text(
                'per person',
                style: TextStyle(fontSize: 10.5, color: WengoColors.muted),
              ),
              const SizedBox(width: 8),
              const Text(
                '·',
                style: TextStyle(fontSize: 11, color: WengoColors.muted),
              ),
              const SizedBox(width: 8),
              Text(
                '${card.totalCost} EGP total',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: WengoColors.muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, this.kid = false});

  final String label;
  final bool kid;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: kid ? WengoColors.kidBg : WengoColors.chipBg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: kid ? const Color(0xFFD8E8D4) : WengoColors.chipLine,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          color: kid ? WengoColors.kidInk : const Color(0xFF6A6F7F),
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: WengoColors.red,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(23),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: WengoColors.red,
          side: const BorderSide(color: WengoColors.red, width: 1.6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(23),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
'@

Write-Dart -Path (Join-Path $aiDir 'chat_history_screen.dart') -Content @'
import 'package:flutter/material.dart';

import 'ai_chat_store.dart';
import 'wengo_theme.dart';
import 'widgets/wengo_bottom_nav.dart';
import 'widgets/wengo_mascot.dart';

/// Past conversations, grouped Today / Last week / Older.
///
/// Tapping a row pops the screen with the chatId; the chat screen then loads it
/// with GET /api/ai/chats/:chatId. "New chat" pops with [newChatResult].
class ChatHistoryScreen extends StatefulWidget {
  const ChatHistoryScreen({super.key, required this.store});

  final AiChatStore store;

  static const String newChatResult = '__new_chat__';

  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  late Future<List<ChatSummary>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.store.load();
  }

  void _reload() {
    setState(() {
      _future = widget.store.load();
    });
  }

  Future<void> _clear() async {
    await widget.store.clear();
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WengoColors.cream,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _TopBar(onBack: () => Navigator.of(context).pop(), onClear: _clear),
            Expanded(
              child: FutureBuilder<List<ChatSummary>>(
                future: _future,
                builder:
                    (
                      BuildContext context,
                      AsyncSnapshot<List<ChatSummary>> snapshot,
                    ) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        );
                      }
                      final List<ChatSummary> chats =
                          snapshot.data ?? const <ChatSummary>[];
                      if (chats.isEmpty) return const _EmptyHistory();
                      return _GroupedList(
                        chats: chats,
                        onTap: (ChatSummary chat) =>
                            Navigator.of(context).pop(chat.chatId),
                      );
                    },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: SizedBox(
                height: 46,
                child: FilledButton(
                  onPressed: () =>
                      Navigator.of(context)
                          .pop(ChatHistoryScreen.newChatResult),
                  style: FilledButton.styleFrom(
                    backgroundColor: WengoColors.red,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(23),
                    ),
                  ),
                  child: const Text(
                    'New chat',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
            // Replace with your app shell's bar; this one only keeps the design
            // complete when the screen is opened on its own.
            const WengoBottomNav(currentIndex: 2),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBack, required this.onClear});

  final VoidCallback onBack;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: onBack,
            child: Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: WengoColors.red,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.chevron_left,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
          const Expanded(
            child: Text(
              'Chat history',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: WengoColors.navy,
              ),
            ),
          ),
          GestureDetector(
            onTap: onClear,
            child: const SizedBox(
              width: 34,
              child: Text(
                'Clear',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: WengoColors.red,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupedList extends StatelessWidget {
  const _GroupedList({required this.chats, required this.onTap});

  final List<ChatSummary> chats;
  final ValueChanged<ChatSummary> onTap;

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final List<ChatSummary> today = <ChatSummary>[];
    final List<ChatSummary> week = <ChatSummary>[];
    final List<ChatSummary> older = <ChatSummary>[];

    for (final ChatSummary chat in chats) {
      final int days = now.difference(chat.lastUsedAt).inDays;
      if (days <= 0) {
        today.add(chat);
      } else if (days < 7) {
        week.add(chat);
      } else {
        older.add(chat);
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      children: <Widget>[
        if (today.isNotEmpty) ...<Widget>[
          const _GroupLabel('TODAY'),
          for (final ChatSummary chat in today)
            _Row(chat: chat, onTap: () => onTap(chat)),
        ],
        if (week.isNotEmpty) ...<Widget>[
          const _GroupLabel('LAST WEEK'),
          for (final ChatSummary chat in week)
            _Row(chat: chat, onTap: () => onTap(chat)),
        ],
        if (older.isNotEmpty) ...<Widget>[
          const _GroupLabel('OLDER'),
          for (final ChatSummary chat in older)
            _Row(chat: chat, onTap: () => onTap(chat)),
        ],
      ],
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10,
          letterSpacing: 0.9,
          fontWeight: FontWeight.w600,
          color: Color(0xFF8A8F9E),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.chat, required this.onTap});

  final ChatSummary chat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final bool isToday = now.difference(chat.lastUsedAt).inDays <= 0;
    final String time = isToday
        ? '${chat.lastUsedAt.hour.toString().padLeft(2, '0')}:'
              '${chat.lastUsedAt.minute.toString().padLeft(2, '0')}'
        : _weekday(chat.lastUsedAt.weekday);

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xBFEBDCC3))),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: WengoColors.line),
              ),
              alignment: Alignment.center,
              child: const WengoMascot(size: 26),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    chat.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: WengoColors.navy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    chat.snippet,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: WengoColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              time,
              style: const TextStyle(fontSize: 10.5, color: Color(0xFF9AA1B2)),
            ),
          ],
        ),
      ),
    );
  }

  static String _weekday(int weekday) {
    const List<String> names = <String>[
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ];
    if (weekday < 1 || weekday > 7) return '';
    return names[weekday - 1];
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: const <Widget>[
            WengoMascot(size: 72),
            SizedBox(height: 12),
            Text(
              'No chats yet',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: WengoColors.navy,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Your conversations with the AI Assistant appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: WengoColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
'@

Write-Dart -Path (Join-Path $widgetsDir 'wengo_mascot.dart') -Content @'
import 'package:flutter/material.dart';

import '../wengo_theme.dart';

/// The assistant character, drawn with a CustomPainter so the app needs no
/// image asset. Replace this file with the real mascot image when the design is
/// final: everything else only uses `WengoMascot(size: ...)`.
class WengoMascot extends StatelessWidget {
  const WengoMascot({super.key, this.size = 40, this.waving = false});

  final double size;
  final bool waving;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MascotPainter(waving: waving)),
    );
  }
}

class _MascotPainter extends CustomPainter {
  _MascotPainter({required this.waving});

  final bool waving;

  static const Color _shadow = Color(0x1A12203C);
  static const Color _feet = Color(0xD912203C);

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.shortestSide;

    // Shadow under the character.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(s * 0.50, s * 0.91),
        width: s * 0.48,
        height: s * 0.09,
      ),
      Paint()..color = _shadow,
    );

    // Body: a soft rounded blob.
    final Paint body = Paint()..color = WengoColors.red;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.20, s * 0.12, s * 0.60, s * 0.64),
        Radius.circular(s * 0.30),
      ),
      body,
    );

    // Arms.
    final Paint arm = Paint()
      ..color = WengoColors.red
      ..strokeWidth = s * 0.075
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(s * 0.235, s * 0.50),
      Offset(s * 0.115, s * 0.40),
      arm,
    );
    canvas.drawLine(
      Offset(s * 0.765, s * 0.50),
      waving ? Offset(s * 0.885, s * 0.22) : Offset(s * 0.885, s * 0.40),
      arm,
    );

    // Eyes.
    final Paint white = Paint()..color = Colors.white;
    final Paint pupil = Paint()..color = WengoColors.navy;
    canvas.drawCircle(Offset(s * 0.41, s * 0.43), s * 0.066, white);
    canvas.drawCircle(Offset(s * 0.59, s * 0.43), s * 0.066, white);
    canvas.drawCircle(Offset(s * 0.42, s * 0.44), s * 0.032, pupil);
    canvas.drawCircle(Offset(s * 0.60, s * 0.44), s * 0.032, pupil);

    // Smile.
    final Path smile = Path()
      ..moveTo(s * 0.445, s * 0.555)
      ..quadraticBezierTo(s * 0.50, s * 0.615, s * 0.555, s * 0.555);
    canvas.drawPath(
      smile,
      Paint()
        ..color = WengoColors.navy
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.028
        ..strokeCap = StrokeCap.round,
    );

    // Feet.
    final Paint feet = Paint()..color = _feet;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(s * 0.40, s * 0.79),
        width: s * 0.16,
        height: s * 0.10,
      ),
      feet,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(s * 0.60, s * 0.79),
        width: s * 0.16,
        height: s * 0.10,
      ),
      feet,
    );
  }

  @override
  bool shouldRepaint(covariant _MascotPainter oldDelegate) =>
      oldDelegate.waving != waving;
}
'@

Write-Dart -Path (Join-Path $widgetsDir 'message_bubble.dart') -Content @'
import 'package:flutter/material.dart';

import '../ai_models.dart';
import '../wengo_theme.dart';
import 'outing_card_tile.dart';
import 'wengo_mascot.dart';

/// One message in the conversation: the user's bubble on the right, the
/// assistant's bubble on the left with the character beside it, and the outing
/// cards under an answer that found any.
class MessageBubble extends StatelessWidget {
  const MessageBubble({super.key, required this.message, this.onCardTap});

  final ChatMessage message;
  final ValueChanged<OutingCard>? onCardTap;

  @override
  Widget build(BuildContext context) {
    final bool isUser = message.role == ChatRole.user;

    if (isUser) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[Flexible(child: _Bubble(message: message))],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const _Avatar(),
            const SizedBox(width: 8),
            Flexible(child: _Bubble(message: message)),
          ],
        ),
        if (message.cards.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          for (final OutingCard card in message.cards)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: OutingCardTile(
                card: card,
                onTap: onCardTap == null ? null : () => onCardTap!(card),
              ),
            ),
        ],
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: WengoColors.line),
      ),
      alignment: Alignment.center,
      child: const WengoMascot(size: 22),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final bool isUser = message.role == ChatRole.user;

    final Color background = isUser
        ? WengoColors.red
        : message.isLimit
        ? WengoColors.redSoft
        : Colors.white;
    final Color border = isUser
        ? WengoColors.red
        : message.isLimit
        ? WengoColors.redLine
        : WengoColors.line;
    final Color textColor = isUser
        ? Colors.white
        : message.isLimit
        ? const Color(0xFF6B3A44)
        : message.isError
        ? WengoColors.red
        : WengoColors.ink;

    const Radius big = Radius.circular(16);
    const Radius small = Radius.circular(6);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: border),
        borderRadius: BorderRadius.only(
          topLeft: big,
          topRight: big,
          bottomLeft: isUser ? big : small,
          bottomRight: isUser ? small : big,
        ),
      ),
      child: Text(
        message.text,
        style: TextStyle(fontSize: 13, height: 1.45, color: textColor),
      ),
    );
  }
}
'@

Write-Dart -Path (Join-Path $widgetsDir 'outing_card_tile.dart') -Content @'
import 'package:flutter/material.dart';

import '../ai_models.dart';
import '../wengo_theme.dart';

/// One outing card: photo on the left, place name, and one subtitle line with
/// the first vibe, the cost per person and the visitors' rating.
///
/// When the outing has no cover photo the tile falls back to a letter tile, so
/// the list keeps its shape (the seeded test data has no photos).
class OutingCardTile extends StatelessWidget {
  const OutingCardTile({super.key, required this.card, this.onTap});

  final OutingCard card;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: WengoColors.line),
          ),
          child: Row(
            children: <Widget>[
              _Thumb(card: card),
              const SizedBox(width: 10),
              Expanded(child: _Info(card: card)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.card});

  final OutingCard card;

  @override
  Widget build(BuildContext context) {
    final String? url = card.coverPhotoUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 66,
        height: 66,
        child: url == null
            ? _LetterTile(letter: _firstLetter(card.placeName))
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (
                  BuildContext context,
                  Object error,
                  StackTrace? stackTrace,
                ) => _LetterTile(letter: _firstLetter(card.placeName)),
              ),
      ),
    );
  }

  static String _firstLetter(String value) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty) return '?';
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }
}

class _LetterTile extends StatelessWidget {
  const _LetterTile({required this.letter});

  final String letter;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFF5EAD6), Color(0xFFEADCC0)],
        ),
      ),
      child: Center(
        child: Text(
          letter,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w700,
            color: Color(0x5212203C),
          ),
        ),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.card});

  final OutingCard card;

  @override
  Widget build(BuildContext context) {
    final String? vibe = card.vibes.isEmpty ? null : card.vibes.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          card.placeName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: WengoColors.navy,
          ),
        ),
        const SizedBox(height: 3),
        Wrap(
          spacing: 6,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            if (vibe != null) ...<Widget>[
              Text(
                vibe,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: WengoColors.muted,
                ),
              ),
              const _Dot(),
            ],
            Text(
              '${card.costPerPerson} EGP per person',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: WengoColors.red,
              ),
            ),
            const _Dot(),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(
                  Icons.star_rounded,
                  size: 13,
                  color: WengoColors.navy,
                ),
                const SizedBox(width: 2),
                Text(
                  card.visitorsAverageRating.toStringAsFixed(1),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: WengoColors.navy,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 3,
      height: 3,
      decoration: const BoxDecoration(
        color: Color(0xFFCFC3AB),
        shape: BoxShape.circle,
      ),
    );
  }
}
'@

Write-Dart -Path (Join-Path $widgetsDir 'suggestion_list.dart') -Content @'
import 'package:flutter/material.dart';

import '../wengo_theme.dart';

/// One row of the TRY ASKING list: tinted icon, the question, a chevron.
class AiSuggestion {
  const AiSuggestion({
    required this.label,
    required this.prompt,
    required this.icon,
    required this.tint,
    required this.iconColor,
  });

  /// Short text on the row.
  final String label;

  /// What actually gets sent to the assistant when the row is tapped.
  final String prompt;

  final IconData icon;
  final Color tint;
  final Color iconColor;
}

const List<AiSuggestion> kDefaultSuggestions = <AiSuggestion>[
  AiSuggestion(
    label: 'Kid-friendly outings',
    prompt: 'Find a kid-friendly outing near me',
    icon: Icons.place_outlined,
    tint: WengoColors.redSoft,
    iconColor: WengoColors.red,
  ),
  AiSuggestion(
    label: 'Plan a full day in Alexandria',
    prompt: 'Plan a one-day outing in Alexandria',
    icon: Icons.calendar_today_outlined,
    tint: Color(0xFFEFEAFB),
    iconColor: Color(0xFF6B4FB3),
  ),
  AiSuggestion(
    label: 'Best sunset spots',
    prompt: 'What are the best places to watch the sunset?',
    icon: Icons.wb_sunny_outlined,
    tint: Color(0xFFFBF3E0),
    iconColor: Color(0xFFC98A16),
  ),
  AiSuggestion(
    label: 'Outings under 200 EGP',
    prompt: 'Show me outings under 200 EGP',
    icon: Icons.account_balance_wallet_outlined,
    tint: Color(0xFFE8F3EE),
    iconColor: Color(0xFF2E7D5B),
  ),
];

class SuggestionList extends StatelessWidget {
  const SuggestionList({
    super.key,
    required this.onSelected,
    this.suggestions = kDefaultSuggestions,
  });

  final ValueChanged<AiSuggestion> onSelected;
  final List<AiSuggestion> suggestions;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        for (int i = 0; i < suggestions.length; i++)
          _SuggestionRow(
            suggestion: suggestions[i],
            showDivider: i != suggestions.length - 1,
            onTap: () => onSelected(suggestions[i]),
          ),
      ],
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({
    required this.suggestion,
    required this.showDivider,
    required this.onTap,
  });

  final AiSuggestion suggestion;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          border: showDivider
              ? const Border(bottom: BorderSide(color: Color(0xFFEBDCC3)))
              : null,
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: suggestion.tint,
                shape: BoxShape.circle,
              ),
              child: Icon(
                suggestion.icon,
                size: 17,
                color: suggestion.iconColor,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                suggestion.label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: WengoColors.navy,
                ),
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: Color(0xFFC6B99E)),
          ],
        ),
      ),
    );
  }
}
'@

Write-Dart -Path (Join-Path $widgetsDir 'wengo_bottom_nav.dart') -Content @'
import 'package:flutter/material.dart';

import '../wengo_theme.dart';

/// The app's bottom bar, drawn here only so the AI screens look like the design
/// on their own. Inside the real app, delete this widget and let the shell
/// (Home / Saved / + / Assistant / Profile) own the navigation.
class WengoBottomNav extends StatelessWidget {
  const WengoBottomNav({
    super.key,
    this.currentIndex = 3,
    this.onTap,
    this.onAddTap,
  });

  /// 0 Home, 1 Saved, 2 Assistant, 3 Profile.
  final int currentIndex;
  final ValueChanged<int>? onTap;
  final VoidCallback? onAddTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 66,
      padding: const EdgeInsets.only(bottom: 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: WengoColors.line)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          _NavItem(
            icon: Icons.home_outlined,
            label: 'Home',
            selected: currentIndex == 0,
            onTap: () => onTap?.call(0),
          ),
          _NavItem(
            icon: Icons.bookmark_border,
            label: 'Saved',
            selected: currentIndex == 1,
            onTap: () => onTap?.call(1),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GestureDetector(
              onTap: onAddTap,
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: WengoColors.red,
                  shape: BoxShape.circle,
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: WengoColors.red.withAlpha(90),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.add, color: Colors.white, size: 24),
              ),
            ),
          ),
          _NavItem(
            icon: Icons.chat_bubble_outline,
            label: 'Assistant',
            selected: currentIndex == 2,
            onTap: () => onTap?.call(2),
          ),
          _NavItem(
            icon: Icons.person_outline,
            label: 'Profile',
            selected: currentIndex == 3,
            onTap: () => onTap?.call(3),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = selected ? WengoColors.red : const Color(0xFF9AA1B2);
    return SizedBox(
      width: 56,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 21, color: color),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 9.5,
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
'@

Write-Dart -Path $mainPath -Content @'
import 'package:flutter/material.dart';

import 'ai/ai_api.dart';
import 'ai/ai_chat_screen.dart';
import 'ai/wengo_theme.dart';

/// Temporary entry point, only so the AI Assistant screen can be run on its
/// own:
///   flutter run -d chrome
/// Replace this file with the app's real entry point (auth, shell, bottom bar)
/// once the rest of Wengo is in place.
void main() {
  runApp(const WengoAiApp());
}

class WengoAiApp extends StatefulWidget {
  const WengoAiApp({super.key});

  @override
  State<WengoAiApp> createState() => _WengoAiAppState();
}

class _WengoAiAppState extends State<WengoAiApp> {
  /// The backend trusts the x-user-id header. This id is the test User
  /// document created earlier; swap in the signed-in user id when auth exists.
  static const String _userId = '010000000000000000000001';

  late final AiApi _api = AiApi(baseUrl: defaultAiBaseUrl(), userId: _userId);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Wengo AI Assistant',
      debugShowCheckedModeBanner: false,
      theme: wengoLightTheme(),
      home: AiChatScreen(api: _api),
    );
  }
}
'@

Write-Host ""
Write-Host ("Done. " + $script:written.Count + " files written.") -ForegroundColor Green

$pubspec = Get-Content -Raw -Path (Join-Path $root 'pubspec.yaml')
$missing = @()
if ($pubspec -notmatch '(?m)^\s+http:') { $missing += 'http' }
if ($pubspec -notmatch '(?m)^\s+shared_preferences:') { $missing += 'shared_preferences' }

if ($missing.Count -gt 0) {
    Write-Host ""
    Write-Host ("Two packages are still missing: " + ($missing -join ', ')) -ForegroundColor Yellow
    Write-Host ("Run this first:  flutter pub add " + ($missing -join ' '))
} else {
    Write-Host "  http and shared_preferences are already in pubspec.yaml"
}

Write-Host ""
Write-Host "Next, two steps:" -ForegroundColor Cyan
Write-Host "  1) Start the backend in another window:  cd C:\wengo-ai-backend   then   npm start"
Write-Host "  2) In this folder:  flutter run -d chrome"
Write-Host ""
Write-Host "The chat screen opens in Chrome and talks to http://localhost:3000."
Write-Host "The user id is the test one, 010000000000000000000001."
