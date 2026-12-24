import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'providers/academics_provider.dart';
import 'providers/calendar_provider.dart';
import 'providers/navigation_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/pages_provider.dart';
import 'providers/recurring_tasks_provider.dart';
import 'providers/sync_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/timetable_provider.dart';
import 'providers/today_tasks_provider.dart';
import 'screens/app_shell.dart';
import 'services/google_drive_service.dart';
import 'services/local_pages_storage.dart';
import 'services/local_preferences_service.dart';
import 'services/local_recurring_storage.dart';
import 'services/local_subjects_storage.dart';
import 'services/local_task_storage.dart';
import 'services/local_timetable_storage.dart';
import 'services/logical_date_service.dart';
import 'services/notification_service.dart';
import 'theme/quire_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const QuireApp());
}

/// Root widget wiring all Quire providers, Obsidian Sage / Mist Forest themes,
/// recurring task auto-population, 4:00 AM rollover, Google Drive sync, and
/// local notifications.
class QuireApp extends StatefulWidget {
  const QuireApp({
    super.key,
    this.taskStorage,
    this.recurringStorage,
    this.pagesStorage,
    this.subjectsStorage,
    this.timetableStorage,
    this.preferencesService,
    this.logicalDateService,
    this.driveService,
    this.notificationService,
    this.enableRolloverTimer = true,
  });

  final LocalTaskStorage? taskStorage;
  final LocalRecurringStorage? recurringStorage;
  final LocalPagesStorage? pagesStorage;
  final LocalSubjectsStorage? subjectsStorage;
  final LocalTimetableStorage? timetableStorage;
  final LocalPreferencesService? preferencesService;
  final LogicalDateService? logicalDateService;
  final GoogleDriveService? driveService;
  final NotificationService? notificationService;
  final bool enableRolloverTimer;

  @override
  State<QuireApp> createState() => _QuireAppState();
}

class _QuireAppState extends State<QuireApp> with WidgetsBindingObserver {
  late final LogicalDateService _dateService;
  late final LocalTaskStorage _taskStorage;
  late final LocalRecurringStorage _recurringStorage;
  late final LocalPagesStorage _pagesStorage;
  late final LocalSubjectsStorage _subjectsStorage;
  late final LocalTimetableStorage _timetableStorage;
  late final LocalPreferencesService _prefsService;
  late final GoogleDriveService _driveService;
  late final NotificationService _notificationService;

  late final ThemeProvider _themeProvider;
  late final NavigationProvider _navigationProvider;
  late final RecurringTasksProvider _recurringProvider;
  late final TodayTasksProvider _todayProvider;
  late final CalendarProvider _calendarProvider;
  late final PagesProvider _pagesProvider;
  late final AcademicsProvider _academicsProvider;
  late final TimetableProvider _timetableProvider;
  late final SyncProvider _syncProvider;
  late final NotificationProvider _notificationProvider;
  bool _reloadingFromRemote = false;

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
    _subjectsStorage = widget.subjectsStorage ?? LocalSubjectsStorage();
    _timetableStorage = widget.timetableStorage ?? LocalTimetableStorage();
    _prefsService = widget.preferencesService ?? LocalPreferencesService();
    _driveService = widget.driveService ?? GoogleDriveService();
    _notificationService =
        widget.notificationService ??
        NotificationService(logicalDateService: _dateService);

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
    _academicsProvider = AcademicsProvider(
      storage: _subjectsStorage,
      clock: _dateService.now,
    );
    _timetableProvider = TimetableProvider(
      storage: _timetableStorage,
      logicalDateService: _dateService,
    );
    _notificationProvider = NotificationProvider(
      notificationService: _notificationService,
      preferencesService: _prefsService,
      taskStorage: _taskStorage,
      logicalDateService: _dateService,
    );
    _syncProvider = SyncProvider(
      driveService: _driveService,
      preferencesService: _prefsService,
      onRemoteDataDownloaded: _reloadAllFromDisk,
    );

    // Cross-provider coordination without tight coupling.
    void scheduleSyncIfLocal() {
      if (!_reloadingFromRemote) {
        _syncProvider.scheduleDebouncedSync();
      }
    }

    _recurringProvider.onRulesChanged = () {
      _todayProvider.syncRecurringRules(_recurringProvider.rules);
      scheduleSyncIfLocal();
    };
    _todayProvider.onExcludeRecurringDate = (ruleId, dateKey) {
      return _recurringProvider.excludeDate(ruleId, dateKey);
    };
    _todayProvider.onTasksChanged = () {
      _calendarProvider.refresh();
      _notificationProvider.rescheduleAll();
      scheduleSyncIfLocal();
    };
    _calendarProvider.onTasksChanged = () {
      _todayProvider.refresh();
      _notificationProvider.rescheduleAll();
      scheduleSyncIfLocal();
    };
    _pagesProvider.onDataChanged = scheduleSyncIfLocal;
    _academicsProvider.onDataChanged = scheduleSyncIfLocal;
    _timetableProvider.onDataChanged = scheduleSyncIfLocal;

    _themeProvider.initialize();
    _bootstrapData();
  }

  Future<void> _bootstrapData() async {
    await _recurringProvider.initialize();
    await Future.wait<void>([
      _todayProvider.initialize(initialRules: _recurringProvider.rules),
      _calendarProvider.initialize(),
      _pagesProvider.initialize(),
      _academicsProvider.initialize(),
      _timetableProvider.initialize(),
    ]);
    await _notificationProvider.initialize();
    await _syncProvider.initialize();
  }

  Future<void> _reloadAllFromDisk() async {
    _reloadingFromRemote = true;
    try {
      await _recurringProvider.initialize();
      await Future.wait<void>([
        _todayProvider.refresh(),
        _calendarProvider.refresh(),
        _pagesProvider.initialize(),
        _academicsProvider.initialize(),
        _timetableProvider.initialize(),
      ]);
      await _notificationProvider.rescheduleAll();
    } finally {
      _reloadingFromRemote = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    if (state == AppLifecycleState.resumed) {
      _todayProvider.checkLogicalDayRollover();
      _calendarProvider.refresh();
      _notificationProvider.rescheduleAll();
      _syncProvider.onAppResumed();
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
    _academicsProvider.dispose();
    _timetableProvider.dispose();
    _notificationProvider.dispose();
    _syncProvider.dispose();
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
        ChangeNotifierProvider<AcademicsProvider>.value(
          value: _academicsProvider,
        ),
        ChangeNotifierProvider<TimetableProvider>.value(
          value: _timetableProvider,
        ),
        ChangeNotifierProvider<NotificationProvider>.value(
          value: _notificationProvider,
        ),
        ChangeNotifierProvider<SyncProvider>.value(value: _syncProvider),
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
