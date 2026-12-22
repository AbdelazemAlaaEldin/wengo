import 'package:flutter/material.dart';

import 'ai_api.dart';
import 'ai_chat_controller.dart';
import 'ai_models.dart';
import 'chat_history_screen.dart';
import 'place_detail_screen.dart';
import 'wengo_theme.dart';
import 'widgets/message_bubble.dart';
import 'widgets/wengo_mascot.dart';

/// The AI Guide screen. One screen covers the three states:
///   - empty: greeting, TRY ASKING list, composer
///   - conversation: bubbles and outing cards
///   - limit: the daily-limit bubble and a locked composer
///
/// Usage:
///   AiChatScreen(api: AiApi(baseUrl: 'http://10.0.2.2:3000', userId: userId))
class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key, required this.api, this.isGuest = false});

  final AiApi api;

  /// Guest mode is View only: the guide can be seen, never used.
  final bool isGuest;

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
    _controller = AiChatController(api: widget.api, isGuest: widget.isGuest);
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
                  ? _EmptyState(onPick: widget.isGuest ? null : _send)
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
              limitReached: _controller.limitReached || widget.isGuest,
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
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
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
          const SizedBox(width: 10),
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
                  'AI Guide',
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

  final ValueChanged<String>? onPick;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        children: <Widget>[
          const WengoMascot(size: 124, waving: true),
          const SizedBox(height: 10),
          const Text(
            "Hi, I'm your AI Guide",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: WengoColors.navy,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'I can help you find outings, plan itineraries\n'
            'and answer questions about places.',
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
          for (final (IconData, Color, String) item
              in const <(IconData, Color, String)>[
                (Icons.favorite_border, Color(0xFFF6D9D2),
                    'Find a kid-friendly outing near me'),
                (Icons.route_outlined, Color(0xFFDCE3F5),
                    'Plan a one-day itinerary'),
                (Icons.wb_sunny_outlined, Color(0xFFF7E8C3),
                    'Best places to watch the sunset'),
                (Icons.payments_outlined, Color(0xFFD8EDDC),
                    'Outings under 200 EGP'),
              ])
            InkWell(
              onTap: onPick == null ? null : () => onPick!(item.$3),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Row(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: item.$2,
                      child: Icon(item.$1, size: 16, color: WengoColors.red),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        item.$3,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: WengoColors.navy,
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right,
                        size: 18, color: Color(0xFFB7BCC9)),
                  ],
                ),
              ),
            ),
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
          PopupMenuButton<String>(
            enabled: enabled,
            offset: const Offset(0, -112),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onSelected: (String choice) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    choice == 'camera'
                        ? 'Take a photo: photo sending is not available in the backend yet.'
                        : 'Choose from gallery: photo sending is not available in the backend yet.',
                  ),
                ),
              );
            },
            itemBuilder: (BuildContext context) =>
                const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'camera',
                child: Row(children: <Widget>[
                  Icon(Icons.photo_camera_outlined,
                      size: 18, color: WengoColors.red),
                  SizedBox(width: 10),
                  Text('Take a photo'),
                ]),
              ),
              PopupMenuItem<String>(
                value: 'gallery',
                child: Row(children: <Widget>[
                  Icon(Icons.photo_library_outlined,
                      size: 18, color: WengoColors.red),
                  SizedBox(width: 10),
                  Text('Choose from gallery'),
                ]),
              ),
            ],
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: WengoColors.red, width: 1.6),
              ),
              child: const Icon(Icons.add, size: 20, color: WengoColors.red),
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
