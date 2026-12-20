import 'package:material_ui/material_ui.dart';

import '../providers/navigation_provider.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';
import 'sync_status_button.dart';

/// Slim left navigation sidebar for Windows desktop layouts (`width >= 800px`).
class SidebarNav extends StatelessWidget {
  const SidebarNav({
    super.key,
    required this.activeTab,
    required this.isDark,
    required this.onSelectTab,
    required this.onOpenSearch,
    required this.onToggleTheme,
  });

  final QuireTab activeTab;
  final bool isDark;
  final ValueChanged<QuireTab> onSelectTab;
  final VoidCallback onOpenSearch;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);

    return Container(
      width: 232,
      decoration: BoxDecoration(
        color: colors.canvas,
        border: Border(right: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    Text(
                      'Quire',
                      style: QuireTypography.editorial(
                        color: colors.textPrimary,
                        fontSize: 32,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.only(top: 10),
                      decoration: BoxDecoration(
                        color: colors.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              for (final tab in QuireTab.values) ...[
                _SidebarItem(
                  icon: activeTab == tab ? tab.activeIcon : tab.icon,
                  label: tab.label,
                  selected: activeTab == tab,
                  onTap: () => onSelectTab(tab),
                ),
                const SizedBox(height: 4),
              ],
              const Spacer(),
              Divider(color: colors.border, height: 24),
              _SidebarItem(
                icon: Icons.search_rounded,
                label: 'Search',
                selected: false,
                onTap: onOpenSearch,
              ),
              const SizedBox(height: 4),
              _SidebarItem(
                icon: isDark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                label: isDark ? 'Mist Forest' : 'Obsidian Sage',
                selected: false,
                onTap: onToggleTheme,
              ),
              const SizedBox(height: 12),
              const SyncStatusButton.sidebar(),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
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
    final colors = QuireColors.of(context);
    final backgroundColor = selected ? colors.accentSoft : Colors.transparent;
    final iconColor = selected ? colors.accent : colors.textMuted;
    final textColor = selected ? colors.textPrimary : colors.textMuted;

    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(QuireRadius.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(QuireRadius.pill),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              Icon(icon, size: 19, color: iconColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
