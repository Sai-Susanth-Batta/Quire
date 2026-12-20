import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quire/main.dart';
import 'package:quire/models/task_item.dart';
import 'package:quire/providers/today_tasks_provider.dart';
import 'package:quire/services/local_preferences_service.dart';
import 'package:quire/services/local_task_storage.dart';
import 'package:quire/services/logical_date_service.dart';
import 'package:quire/theme/quire_colors.dart';

class _InMemoryTaskStorage extends LocalTaskStorage {
  _InMemoryTaskStorage({super.logicalDateService});

  final Map<String, List<TaskItem>> _store = <String, List<TaskItem>>{};

  @override
  Future<List<TaskItem>> loadTasksForDate(String dateKey) async {
    return List<TaskItem>.of(_store[dateKey] ?? const <TaskItem>[]);
  }

  @override
  Future<void> saveTasksForDate(String dateKey, List<TaskItem> tasks) async {
    _store[dateKey] = List<TaskItem>.of(tasks);
  }

  @override
  Future<List<TaskItem>> loadPastUnfinishedTasks(String activeDateKey) async {
    final keys = _store.keys
        .where((key) => key.compareTo(activeDateKey) < 0)
        .toList()
      ..sort();
    final result = <TaskItem>[];
    for (final key in keys) {
      for (final task in _store[key]!) {
        if (!task.completed && !task.dropped) {
          result.add(task);
        }
      }
    }
    return result;
  }
}

class _InMemoryPreferencesService extends LocalPreferencesService {
  ThemeMode _mode = ThemeMode.dark;

  @override
  Future<ThemeMode> loadThemeMode() async => _mode;

  @override
  Future<void> saveThemeMode(ThemeMode mode) async {
    _mode = mode;
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('LogicalDateService (4:00 AM reset)', () {
    test('treats 03:59:59 as previous logical day and 04:00:00 as new day', () {
      final service = LogicalDateService();
      final beforeReset = DateTime(2026, 12, 20, 3, 59, 59);
      final atReset = DateTime(2026, 12, 20, 4, 0, 0);

      expect(service.activeLogicalDateKey(beforeReset), '2026-12-19');
      expect(service.isBeforeResetWindow(beforeReset), isTrue);

      expect(service.activeLogicalDateKey(atReset), '2026-12-20');
      expect(service.isBeforeResetWindow(atReset), isFalse);
    });

    test('computes duration until next 4:00 AM boundary', () {
      final service = LogicalDateService();
      final twoAm = DateTime(2026, 12, 20, 2, 30);
      final fiveAm = DateTime(2026, 12, 20, 5, 0);

      expect(
        service.durationUntilNextRollover(twoAm),
        const Duration(hours: 1, minutes: 30),
      );
      expect(
        service.durationUntilNextRollover(fiveAm),
        const Duration(hours: 23),
      );
    });
  });

  group('LocalTaskStorage & TodayTasksProvider', () {
    late Directory tempDir;
    late LogicalDateService dateService;
    late LocalTaskStorage storage;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('quire_phase1_test_');
      dateService = LogicalDateService(
        clock: () => DateTime(2026, 12, 20, 10, 0),
      );
      storage = LocalTaskStorage(
        baseDirectory: tempDir,
        logicalDateService: dateService,
      );
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('filters out completed and dropped tasks from past unfinished', () async {
      final nowUtc = DateTime.utc(2026, 12, 19, 8, 0);
      await storage.saveTasksForDate('2026-12-19', <TaskItem>[
        TaskItem(
          id: 'unfinished-1',
          title: 'Finish K.N. King ch 4',
          date: '2026-12-19',
          createdAt: nowUtc,
          updatedAt: nowUtc,
        ),
        TaskItem(
          id: 'done-1',
          title: 'Already completed',
          date: '2026-12-19',
          completed: true,
          createdAt: nowUtc,
          updatedAt: nowUtc,
        ),
        TaskItem(
          id: 'dropped-1',
          title: 'Intentionally dropped',
          date: '2026-12-19',
          dropped: true,
          createdAt: nowUtc,
          updatedAt: nowUtc,
        ),
      ]);

      final past = await storage.loadPastUnfinishedTasks('2026-12-20');
      expect(past.map((t) => t.id).toList(), <String>['unfinished-1']);
    });

    test('supports add, toggle, update, move, reschedule, and drop', () async {
      final nowUtc = DateTime.utc(2026, 12, 18, 9, 0);
      await storage.saveTasksForDate('2026-12-18', <TaskItem>[
        TaskItem(
          id: 'p-move',
          title: 'Move me',
          date: '2026-12-18',
          createdAt: nowUtc,
          updatedAt: nowUtc,
        ),
        TaskItem(
          id: 'p-reschedule',
          title: 'Reschedule me',
          date: '2026-12-18',
          createdAt: nowUtc,
          updatedAt: nowUtc,
        ),
        TaskItem(
          id: 'p-drop',
          title: 'Drop me',
          date: '2026-12-18',
          createdAt: nowUtc,
          updatedAt: nowUtc,
        ),
      ]);

      final provider = TodayTasksProvider(
        storage: storage,
        logicalDateService: dateService,
        enableRolloverTimer: false,
      );
      await provider.initialize();

      expect(provider.activeDateKey, '2026-12-20');
      expect(provider.pastUnfinishedTasks.length, 3);

      await provider.addTask('Review linear algebra notes');
      expect(provider.todayTasks.length, 1);

      final added = provider.todayTasks.first;
      await provider.toggleTaskCompleted(added.id);
      expect(provider.todayTasks.first.completed, isTrue);

      await provider.updateTask(
        provider.todayTasks.first,
        title: 'Review eigenvalues',
        description: 'Focus on diagonalization proof',
      );
      expect(provider.todayTasks.first.title, 'Review eigenvalues');
      expect(
        provider.todayTasks.first.description,
        'Focus on diagonalization proof',
      );

      final moveTask = provider.pastUnfinishedTasks.firstWhere(
        (t) => t.id == 'p-move',
      );
      await provider.moveToToday(moveTask);
      expect(provider.todayTasks.any((t) => t.id == 'p-move'), isTrue);

      final rescheduleTask = provider.pastUnfinishedTasks.firstWhere(
        (t) => t.id == 'p-reschedule',
      );
      await provider.rescheduleTask(rescheduleTask, DateTime(2026, 12, 24));
      final futureTasks = await storage.loadTasksForDate('2026-12-24');
      expect(futureTasks.map((t) => t.id), contains('p-reschedule'));

      final dropTask = provider.pastUnfinishedTasks.firstWhere(
        (t) => t.id == 'p-drop',
      );
      await provider.dropTask(dropTask);
      expect(provider.pastUnfinishedTasks, isEmpty);

      final archivedOrigin = await storage.loadTasksForDate('2026-12-18');
      final archivedDrop = archivedOrigin.firstWhere((t) => t.id == 'p-drop');
      expect(archivedDrop.dropped, isTrue);

      provider.dispose();
    });
  });

  group('QuireApp responsive shell & theme toggle', () {
    testWidgets('opens Today in dark mode, adds task, opens modal, and toggles theme', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final dateService = LogicalDateService(
        clock: () => DateTime(2026, 12, 20, 12, 0),
      );
      final storage = _InMemoryTaskStorage(logicalDateService: dateService);
      final prefs = _InMemoryPreferencesService();

      await tester.pumpWidget(
        QuireApp(
          taskStorage: storage,
          preferencesService: prefs,
          logicalDateService: dateService,
          enableRolloverTimer: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Quire'), findsOneWidget);
      expect(find.text('Today'), findsWidgets);
      expect(find.text('2026-12-20'), findsOneWidget);
      expect(find.text('A clear canvas for today'), findsOneWidget);
      expect(find.text('Mist Forest'), findsOneWidget);

      final appBefore = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(appBefore.themeMode, ThemeMode.dark);
      expect(QuireColors.dark.canvas, const Color(0xFF0D110F));

      await tester.enterText(
        find.byType(TextField),
        'Read K.N. King chapter 5',
      );
      await tester.pump();
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      expect(find.text('Read K.N. King chapter 5'), findsOneWidget);

      await tester.tap(find.text('Read K.N. King chapter 5'));
      await tester.pumpAndSettle();
      expect(find.text('Description'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mist Forest'));
      await tester.pumpAndSettle();

      final appAfter = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(appAfter.themeMode, ThemeMode.light);
      expect(find.text('Obsidian Sage'), findsOneWidget);
    });

    testWidgets('switches to floating pill bottom nav on mobile width', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final dateService = LogicalDateService(
        clock: () => DateTime(2026, 12, 20, 12, 0),
      );
      final storage = _InMemoryTaskStorage(logicalDateService: dateService);
      final prefs = _InMemoryPreferencesService();

      await tester.pumpWidget(
        QuireApp(
          taskStorage: storage,
          preferencesService: prefs,
          logicalDateService: dateService,
          enableRolloverTimer: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Quire'), findsOneWidget);
      expect(find.text('Sync Now'), findsNothing);
      expect(find.byTooltip('Sync Now (Phase 4)'), findsOneWidget);
      expect(find.byTooltip('Academics'), findsOneWidget);
      expect(find.byTooltip('Calendar'), findsOneWidget);
      expect(find.byTooltip('Pages'), findsOneWidget);
    });
  });
}
