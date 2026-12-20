import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'providers/calendar_provider.dart';
import 'providers/navigation_provider.dart';
import 'providers/pages_provider.dart';
import 'providers/recurring_tasks_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/today_tasks_provider.dart';
import 'screens/app_shell.dart';
import 'services/local_pages_storage.dart';
import 'services/local_preferences_service.dart';
import 'services/local_recurring_storage.dart';
import 'services/local_task_storage.dart';
import 'services/logical_date_service.dart';
import 'theme/quire_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const QuireApp());
}

/// Root widget wiring Phase 1 & Phase 2 providers, Obsidian Sage / Mist Forest
/// themes, recurring task auto-population, and 4:00 AM rollover checks.
class QuireApp extends StatefulWidget {
  const QuireApp({
    super.key,
    this.taskStorage,
    this.recurringStorage,
    this.pagesStorage,
    this.preferencesService,
    this.logicalDateService,
    this.enableRolloverTimer = true,
  });

  final LocalTaskStorage? taskStorage;
  final LocalRecurringStorage? recurringStorage;
  final LocalPagesStorage? pagesStorage;
  final LocalPreferencesService? preferencesService;
  final LogicalDateService? logicalDateService;
  final bool enableRolloverTimer;

  @override
  State<QuireApp> createState() => _QuireAppState();
}

class _QuireAppState extends State<QuireApp> with WidgetsBindingObserver {
  late final LogicalDateService _dateService;
  late final LocalTaskStorage _taskStorage;
  late final LocalRecurringStorage _recurringStorage;
  late final LocalPagesStorage _pagesStorage;
  late final LocalPreferencesService _prefsService;

  late final ThemeProvider _themeProvider;
  late final NavigationProvider _navigationProvider;
  late final RecurringTasksProvider _recurringProvider;
  late final TodayTasksProvider _todayProvider;
  late final CalendarProvider _calendarProvider;
  late final PagesProvider _pagesProvider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _dateService = widget.logicalDateService ?? LogicalDateService();
    _taskStorage =
        widget.taskStorage ??
        LocalTaskStorage(logicalDateService: _dateService);
    _recurringStorage = widget.recurringStorage ?? LocalRecurringStorage();
    _pagesStorage = widget.pagesStorage ?? LocalPagesStorage();
    _prefsService = widget.preferencesService ?? LocalPreferencesService();

    _themeProvider = ThemeProvider(preferencesService: _prefsService);
    _navigationProvider = NavigationProvider();
    _recurringProvider = RecurringTasksProvider(
      storage: _recurringStorage,
      logicalDateService: _dateService,
    );
    _todayProvider = TodayTasksProvider(
      storage: _taskStorage,
      logicalDateService: _dateService,
      enableRolloverTimer: widget.enableRolloverTimer,
    );
    _calendarProvider = CalendarProvider(
      storage: _taskStorage,
      logicalDateService: _dateService,
    );
    _pagesProvider = PagesProvider(
      storage: _pagesStorage,
      clock: _dateService.now,
    );

    // Wire cross-provider sync without tight coupling.
    _recurringProvider.onRulesChanged = () {
      _todayProvider.syncRecurringRules(_recurringProvider.rules);
    };
    _todayProvider.onExcludeRecurringDate = (ruleId, dateKey) {
      return _recurringProvider.excludeDate(ruleId, dateKey);
    };
    _todayProvider.onTasksChanged = () {
      _calendarProvider.refresh();
    };
    _calendarProvider.onTasksChanged = () {
      _todayProvider.refresh();
    };

    _themeProvider.initialize();
    _bootstrapData();
  }

  Future<void> _bootstrapData() async {
    await _recurringProvider.initialize();
    await Future.wait<void>([
      _todayProvider.initialize(initialRules: _recurringProvider.rules),
      _calendarProvider.initialize(),
      _pagesProvider.initialize(),
    ]);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    if (state == AppLifecycleState.resumed) {
      _todayProvider.checkLogicalDayRollover();
      _calendarProvider.refresh();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _pagesProvider.flushPendingSave();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _themeProvider.dispose();
    _navigationProvider.dispose();
    _recurringProvider.dispose();
    _todayProvider.dispose();
    _calendarProvider.dispose();
    _pagesProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<LocalTaskStorage>.value(value: _taskStorage),
        ChangeNotifierProvider<ThemeProvider>.value(value: _themeProvider),
        ChangeNotifierProvider<NavigationProvider>.value(
          value: _navigationProvider,
        ),
        ChangeNotifierProvider<RecurringTasksProvider>.value(
          value: _recurringProvider,
        ),
        ChangeNotifierProvider<TodayTasksProvider>.value(value: _todayProvider),
        ChangeNotifierProvider<CalendarProvider>.value(
          value: _calendarProvider,
        ),
        ChangeNotifierProvider<PagesProvider>.value(value: _pagesProvider),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, theme, _) => MaterialApp(
          title: 'Quire',
          debugShowCheckedModeBanner: false,
          theme: QuireTheme.light(),
          darkTheme: QuireTheme.dark(),
          themeMode: theme.themeMode,
          home: const AppShell(),
        ),
      ),
    );
  }
}
