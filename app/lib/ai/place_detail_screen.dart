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
