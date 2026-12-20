import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/navigation_provider.dart';
import '../providers/pages_provider.dart';
import '../providers/theme_provider.dart';
import '../services/local_task_storage.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';
import '../widgets/floating_pill_nav.dart';
import '../widgets/global_search_dialog.dart';
import '../widgets/sidebar_nav.dart';
import '../widgets/sync_status_button.dart';
import 'calendar_screen.dart';
import 'pages_screen.dart';
import 'placeholder_screen.dart';
import 'today_screen.dart';

/// Responsive shell switching between a slim desktop sidebar (`width >= 800px`)
/// and a mobile top bar + floating pill bottom navigation bar (`width < 800px`).
class AppShell extends StatelessWidget {
  const AppShell({super.key});

  static const double desktopBreakpoint = 800;

  Widget _screenForTab(QuireTab tab) {
    return switch (tab) {
      QuireTab.today => const TodayScreen(),
      QuireTab.academics => const PlaceholderScreen(
        tab: QuireTab.academics,
        phaseLabel: 'Phase 3',
        description:
            'Your calm study hub for subjects, textbook PDFs with auto-saved reading progress, quick "+ Read" tasks, and course resource links.',
        highlights: <String>[
          'Subject Archive & Safe Trash',
          'Auto-Bookmarking PDF Viewer',
          '+ Read Tasks',
          'Resource Links',
        ],
      ),
      QuireTab.calendar => const CalendarScreen(),
      QuireTab.pages => const PagesScreen(),
    };
  }

  double _maxWidthForTab(QuireTab tab) {
    return switch (tab) {
      QuireTab.pages => 1020,
      QuireTab.calendar => 840,
      QuireTab.today || QuireTab.academics => 780,
    };
  }

  void _selectTab(BuildContext context, QuireTab tab) {
    final current = context.read<NavigationProvider>().activeTab;
    if (current == QuireTab.pages && tab != QuireTab.pages) {
      context.read<PagesProvider>().flushPendingSave();
    }
    context.read<NavigationProvider>().selectTab(tab);
  }

  void _openSearch(BuildContext context) {
    showGlobalSearchDialog(
      context,
      taskStorage: context.read<LocalTaskStorage>(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeTab = context.watch<NavigationProvider>().activeTab;
    final themeProvider = context.watch<ThemeProvider>();
    final isDesktop = MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    final colors = QuireColors.of(context);

    final content = IndexedStack(
      index: activeTab.index,
      children: [for (final tab in QuireTab.values) _screenForTab(tab)],
    );

    if (isDesktop) {
      return Scaffold(
        backgroundColor: colors.canvas,
        body: Row(
          children: [
            SidebarNav(
              activeTab: activeTab,
              isDark: themeProvider.isDark,
              onSelectTab: (tab) => _selectTab(context, tab),
              onOpenSearch: () => _openSearch(context),
              onToggleTheme: themeProvider.toggleTheme,
            ),
            Expanded(
              child: SafeArea(
                left: false,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: _maxWidthForTab(activeTab),
                    ),
                    child: content,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: colors.canvas,
      body: Stack(
        children: [
          Column(
            children: [
              _MobileTopBar(
                isDark: themeProvider.isDark,
                onOpenSearch: () => _openSearch(context),
                onToggleTheme: themeProvider.toggleTheme,
              ),
              Expanded(child: content),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FloatingPillNav(
              activeTab: activeTab,
              onSelectTab: (tab) => _selectTab(context, tab),
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileTopBar extends StatelessWidget {
  const _MobileTopBar({
    required this.isDark,
    required this.onOpenSearch,
    required this.onToggleTheme,
  });

  final bool isDark;
  final VoidCallback onOpenSearch;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);

    return SafeArea(
      bottom: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 10, 6),
        child: Row(
          children: [
            Text(
              'Quire',
              style: QuireTypography.editorial(
                color: colors.textPrimary,
                fontSize: 28,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(width: 5),
            Container(
              width: 5.5,
              height: 5.5,
              margin: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                color: colors.accent,
                shape: BoxShape.circle,
              ),
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Search',
              onPressed: onOpenSearch,
              icon: Icon(
                Icons.search_rounded,
                size: 21,
                color: colors.textMuted,
              ),
            ),
            IconButton(
              tooltip: isDark
                  ? 'Switch to Mist Forest'
                  : 'Switch to Obsidian Sage',
              onPressed: onToggleTheme,
              icon: Icon(
                isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                size: 20,
                color: colors.textMuted,
              ),
            ),
            const SyncStatusButton.compact(),
          ],
        ),
      ),
    );
  }
}
