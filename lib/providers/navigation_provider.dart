import 'package:material_ui/material_ui.dart';

/// Primary top-level destinations in Quire.
enum QuireTab {
  today(
    label: 'Today',
    accentPhrase: 'quiet focus',
    icon: Icons.wb_sunny_outlined,
    activeIcon: Icons.wb_sunny_rounded,
  ),
  timetable(
    label: 'Timetable',
    accentPhrase: 'daily rhythm',
    icon: Icons.schedule_outlined,
    activeIcon: Icons.schedule_rounded,
  ),
  academics(
    label: 'Academics',
    accentPhrase: 'study hub',
    icon: Icons.menu_book_outlined,
    activeIcon: Icons.menu_book_rounded,
  ),
  calendar(
    label: 'Calendar',
    accentPhrase: 'looking ahead',
    icon: Icons.calendar_today_outlined,
    activeIcon: Icons.calendar_today_rounded,
  ),
  pages(
    label: 'Pages',
    accentPhrase: 'notes & links',
    icon: Icons.article_outlined,
    activeIcon: Icons.article_rounded,
  );

  const QuireTab({
    required this.label,
    required this.accentPhrase,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final String accentPhrase;
  final IconData icon;
  final IconData activeIcon;
}

/// Manages active top-level navigation tab selection.
class NavigationProvider extends ChangeNotifier {
  QuireTab _activeTab = QuireTab.today;

  QuireTab get activeTab => _activeTab;

  void selectTab(QuireTab tab) {
    if (_activeTab == tab) return;
    _activeTab = tab;
    notifyListeners();
  }
}
