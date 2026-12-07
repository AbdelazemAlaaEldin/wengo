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
