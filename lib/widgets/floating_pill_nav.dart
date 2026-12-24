import 'package:material_ui/material_ui.dart';

import '../providers/navigation_provider.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Floating pill bottom navigation bar for narrow/mobile layouts (`width < 800px`).
class FloatingPillNav extends StatelessWidget {
  const FloatingPillNav({
    super.key,
    required this.activeTab,
    required this.onSelectTab,
  });

  final QuireTab activeTab;
  final ValueChanged<QuireTab> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        child: Center(
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 368),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            decoration: BoxDecoration(
              color: colors.elevated.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(QuireRadius.pill),
              border: Border.all(color: colors.border),
              boxShadow: [
                BoxShadow(
                  color: colors.shadow,
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final tab in QuireTab.values)
                  Expanded(
                    child: _PillIconButton(
                      tab: tab,
                      selected: activeTab == tab,
                      onTap: () => onSelectTab(tab),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PillIconButton extends StatelessWidget {
  const _PillIconButton({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final QuireTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);

    return Tooltip(
      message: tab.label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected ? colors.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(QuireRadius.pill),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(QuireRadius.pill),
            child: SizedBox(
              height: 44,
              child: Icon(
                selected ? tab.activeIcon : tab.icon,
                size: 21,
                color: selected ? colors.accent : colors.textMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
