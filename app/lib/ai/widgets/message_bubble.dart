import 'package:flutter/material.dart';

import '../ai_models.dart';
import '../wengo_theme.dart';
import 'itinerary_card_tile.dart';
import 'outing_card_tile.dart';
import 'wengo_mascot.dart';

/// One message in the conversation: the user's bubble on the right, the
/// assistant's bubble on the left with the character beside it, then the day-plan
/// cards and the outing cards under an answer that found any.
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
        if (message.itineraries.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          for (final ItineraryCard plan in message.itineraries)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: ItineraryCardTile(plan: plan),
            ),
        ],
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
