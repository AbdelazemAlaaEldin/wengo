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
