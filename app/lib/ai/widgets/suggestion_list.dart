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
