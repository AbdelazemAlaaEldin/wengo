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
