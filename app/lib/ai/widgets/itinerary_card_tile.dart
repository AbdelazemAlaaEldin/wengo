import 'package:flutter/material.dart';

import '../ai_models.dart';
import '../wengo_theme.dart';

/// One day plan as a card: the plan's title, its city and total, then every stop
/// in order with its time, its cost and its note.
///
/// Every value comes from the itinerary document the backend returned, nothing
/// is computed or invented here. Place names are shown exactly as stored, so an
/// Arabic stop stays Arabic inside an English plan.
class ItineraryCardTile extends StatelessWidget {
  const ItineraryCardTile({super.key, required this.plan});

  final ItineraryCard plan;

  @override
  Widget build(BuildContext context) {
    final int stopCount = plan.steps.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: WengoColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            plan.title,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: WengoColors.navy,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (plan.city != null &&
                  plan.city!.trim().isNotEmpty) ...<Widget>[
                Text(
                  plan.city!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: WengoColors.muted,
                  ),
                ),
                const _Dot(),
              ],
              Text(
                '${plan.totalCost} EGP total',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: WengoColors.red,
                ),
              ),
              if (stopCount > 0) ...<Widget>[
                const _Dot(),
                Text(
                  stopCount == 1 ? '1 stop' : '$stopCount stops',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: WengoColors.muted,
                  ),
                ),
              ],
            ],
          ),
          if (stopCount > 0) ...<Widget>[
            const SizedBox(height: 10),
            const Divider(height: 1, thickness: 1, color: WengoColors.chipLine),
            const SizedBox(height: 10),
            for (int i = 0; i < stopCount; i += 1) ...<Widget>[
              _StopRow(stop: plan.steps[i]),
              if (i != stopCount - 1) const SizedBox(height: 10),
            ],
          ],
        ],
      ),
    );
  }
}

class _StopRow extends StatelessWidget {
  const _StopRow({required this.stop});

  final ItineraryStop stop;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 46,
          padding: const EdgeInsets.symmetric(vertical: 3),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: WengoColors.chipBg,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: WengoColors.chipLine),
          ),
          child: Text(
            stop.time.trim().isEmpty ? '—' : stop.time.trim(),
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: WengoColors.navy,
            ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                stop.place,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: WengoColors.ink,
                  height: 1.25,
                ),
              ),
              if (stop.description.trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  stop.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: WengoColors.muted,
                    height: 1.3,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (stop.cost > 0) ...<Widget>[
          const SizedBox(width: 8),
          Text(
            '${stop.cost} EGP',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: WengoColors.red,
            ),
          ),
        ],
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
