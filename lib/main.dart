import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'providers/navigation_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/today_tasks_provider.dart';
import 'screens/app_shell.dart';
import 'services/local_preferences_service.dart';
import 'services/local_task_storage.dart';
import 'services/logical_date_service.dart';
import 'theme/quire_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const QuireApp());
}

/// Root widget wiring providers, Obsidian Sage / Mist Forest themes,
/// and 4:00 AM logical day rollover checks on app resume.
class QuireApp extends StatelessWidget {
  const QuireApp({
    super.key,
    this.taskStorage,
    this.preferencesService,
    this.logicalDateService,
    this.enableRolloverTimer = true,
  });

  final LocalTaskStorage? taskStorage;
  final LocalPreferencesService? preferencesService;
  final LogicalDateService? logicalDateService;
  final bool enableRolloverTimer;

  @override
  Widget build(BuildContext context) {
    final dateService = logicalDateService ?? LogicalDateService();
    final storage =
        taskStorage ?? LocalTaskStorage(logicalDateService: dateService);
    final prefs = preferencesService ?? LocalPreferencesService();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(preferencesService: prefs)..initialize(),
        ),
        ChangeNotifierProvider(create: (_) => NavigationProvider()),
        ChangeNotifierProvider(
          create: (_) => TodayTasksProvider(
            storage: storage,
            logicalDateService: dateService,
            enableRolloverTimer: enableRolloverTimer,
          )..initialize(),
        ),
      ],
      child: const _QuireLifecycleView(),
    );
  }
}

class _QuireLifecycleView extends StatefulWidget {
  const _QuireLifecycleView();

  @override
  State<_QuireLifecycleView> createState() => _QuireLifecycleViewState();
}

class _QuireLifecycleViewState extends State<_QuireLifecycleView>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<TodayTasksProvider>().checkLogicalDayRollover();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<ThemeProvider>().themeMode;

    return MaterialApp(
      title: 'Quire',
      debugShowCheckedModeBanner: false,
      theme: QuireTheme.light(),
      darkTheme: QuireTheme.dark(),
      themeMode: themeMode,
      home: const AppShell(),
    );
  }
}
