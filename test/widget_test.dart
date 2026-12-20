import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quire/main.dart';
import 'package:quire/models/note_page.dart';
import 'package:quire/models/recurring_rule.dart';
import 'package:quire/models/search_result.dart';
import 'package:quire/models/task_item.dart';
import 'package:quire/providers/recurring_tasks_provider.dart';
import 'package:quire/providers/today_tasks_provider.dart';
import 'package:quire/services/global_search_service.dart';
import 'package:quire/services/link_parser.dart';
import 'package:quire/services/local_pages_storage.dart';
import 'package:quire/services/local_preferences_service.dart';
import 'package:quire/services/local_recurring_storage.dart';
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
  Future<Map<String, List<TaskItem>>> loadAllTasksByDate() async {
    return <String, List<TaskItem>>{
      for (final entry in _store.entries)
        if (entry.value.isNotEmpty) entry.key: List<TaskItem>.of(entry.value),
    };
  }
}

class _InMemoryRecurringStorage extends LocalRecurringStorage {
  List<RecurringRule> _rules = <RecurringRule>[];

  @override
  Future<List<RecurringRule>> loadRules() async =>
      List<RecurringRule>.of(_rules);

  @override
  Future<void> saveRules(List<RecurringRule> rules) async {
    _rules = List<RecurringRule>.of(rules);
  }
}

class _InMemoryPagesStorage extends LocalPagesStorage {
  final Map<String, NotePage> _pages = <String, NotePage>{};

  @override
  Future<List<NotePage>> loadAllPages() async {
    final list = _pages.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  @override
  Future<void> savePage(NotePage page) async {
    _pages[page.id] = page;
  }

  @override
  Future<void> deletePage(String id) async {
    _pages.remove(id);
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

  group('RecurringRule & LinkParser & GlobalSearchService', () {
    test('matches daily, weekly, startDate, and excludedDates accurately', () {
      final nowUtc = DateTime.utc(2026, 12, 16, 10, 0);
      final wedRule = RecurringRule(
        id: 'r-wed',
        title: 'DS Lab Prep',
        frequency: RecurrenceFrequency.weekly,
        weekdays: const <int>[DateTime.wednesday],
        startDate: '2026-12-16',
        excludedDates: const <String>['2026-12-30'],
        createdAt: nowUtc,
        updatedAt: nowUtc,
      );

      expect(wedRule.humanLabel, 'Every Wednesday');
      // 2026-12-16 is Wednesday
      expect(wedRule.matchesDate(DateTime(2026, 12, 16), '2026-12-16'), isTrue);
      // 2026-12-17 is Thursday
      expect(
        wedRule.matchesDate(DateTime(2026, 12, 17), '2026-12-17'),
        isFalse,
      );
      // Excluded Wednesday
      expect(
        wedRule.matchesDate(DateTime(2026, 12, 30), '2026-12-30'),
        isFalse,
      );
    });

    test('parses markdown links and bare URLs with trailing punctuation', () {
      final links = LinkParser.extractLinks(
        'Watch [MIT OCW](https://ocw.mit.edu/1806) and visit https://dart.dev, or www.flutter.dev.',
      );
      expect(links.length, 3);
      expect(links[0].label, 'MIT OCW');
      expect(links[0].url, 'https://ocw.mit.edu/1806');
      expect(links[1].url, 'https://dart.dev');
      expect(links[2].url, 'https://www.flutter.dev');
    });

    test('searches across pages and all-date tasks', () {
      const search = GlobalSearchService();
      final nowUtc = DateTime.utc(2026, 12, 20, 12, 0);
      final pages = <NotePage>[
        NotePage(
          id: 'pg-1',
          title: 'Operating Systems Syllabus',
          content: 'Paging and virtual memory notes',
          createdAt: nowUtc,
          updatedAt: nowUtc,
        ),
      ];
      final tasks = <TaskItem>[
        TaskItem(
          id: 't-1',
          title: 'Submit virtual memory lab',
          date: '2026-12-28',
          isDeadline: true,
          createdAt: nowUtc,
          updatedAt: nowUtc,
        ),
      ];

      final hits = search.search(
        rawQuery: 'virtual memory',
        pages: pages,
        tasks: tasks,
      );
      expect(hits.length, 2);
      expect(hits[0].kind, SearchResultKind.page);
      expect(hits[1].kind, SearchResultKind.task);
      expect(hits[1].dateKey, '2026-12-28');
    });
  });

  group('Local disk storage round-trips', () {
    late Directory tempDir;
    late LogicalDateService dateService;
    late LocalTaskStorage storage;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('quire_phase2_test_');
      dateService = LogicalDateService(
        clock: () => DateTime(2026, 12, 20, 10, 0), // Sunday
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

    test('persists recurring rules and auto-populates without duplicates', () async {
      final recurringStorage = LocalRecurringStorage(baseDirectory: tempDir);
      final recurring = RecurringTasksProvider(
        storage: recurringStorage,
        logicalDateService: dateService,
      );
      await recurring.initialize();
      await recurring.createRule(
        title: 'Daily spaced repetition',
        frequency: RecurrenceFrequency.daily,
        startDate: '2026-12-20',
      );

      final today1 = TodayTasksProvider(
        storage: storage,
        logicalDateService: dateService,
        enableRolloverTimer: false,
      );
      await today1.initialize(initialRules: recurring.rules);
      expect(today1.todayTasks.length, 1);
      today1.dispose();

      // Simulate restart — should NOT duplicate the task.
      final today2 = TodayTasksProvider(
        storage: storage,
        logicalDateService: dateService,
        enableRolloverTimer: false,
        onExcludeRecurringDate: recurring.excludeDate,
      );
      await today2.initialize(initialRules: recurring.rules);
      expect(today2.todayTasks.length, 1);

      // Removing today's instance excludes today so next restart won't re-add it.
      await today2.removeTodayTask(today2.todayTasks.first.id);
      expect(today2.todayTasks, isEmpty);
      today2.dispose();

      final today3 = TodayTasksProvider(
        storage: storage,
        logicalDateService: dateService,
        enableRolloverTimer: false,
      );
      await today3.initialize(initialRules: recurring.rules);
      expect(today3.todayTasks, isEmpty);
      today3.dispose();
      recurring.dispose();
    });

    test('round-trips pages as markdown files with frontmatter', () async {
      final pagesStorage = LocalPagesStorage(baseDirectory: tempDir);
      final nowUtc = DateTime.utc(2026, 12, 20, 8, 30);
      final page = NotePage(
        id: 'abc-123',
        title: 'Compiler Design',
        content: 'Read [Dragon Book](https://example.com) chapter 3.',
        createdAt: nowUtc,
        updatedAt: nowUtc,
      );

      await pagesStorage.savePage(page);
      final loaded = await pagesStorage.loadAllPages();
      expect(loaded.length, 1);
      expect(loaded.first.id, 'abc-123');
      expect(loaded.first.title, 'Compiler Design');
      expect(loaded.first.content, page.content);

      // Raw markdown file without frontmatter should still parse gracefully.
      final rawFile = File('${tempDir.path}${Platform.pathSeparator}pages${Platform.pathSeparator}raw-note.md');
      await rawFile.writeAsString('# Quick Idea\nRemember to check https://dart.dev');
      final withRaw = await pagesStorage.loadAllPages();
      expect(withRaw.any((p) => p.title == 'Quick Idea'), isTrue);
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
  });

  group('QuireApp Phase 2 navigation & features', () {
    testWidgets('desktop: Today, Calendar, Pages, and Global Search work end to end', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final dateService = LogicalDateService(
        clock: () => DateTime(2026, 12, 20, 12, 0),
      );
      final taskStorage = _InMemoryTaskStorage(
        logicalDateService: dateService,
      );
      final recurringStorage = _InMemoryRecurringStorage();
      final pagesStorage = _InMemoryPagesStorage();
      final prefs = _InMemoryPreferencesService();

      await pagesStorage.savePage(
        NotePage(
          id: 'page-1',
          title: 'Algorithms Notes',
          content: 'Review [CLRS](https://mitpress.mit.edu) graphs.',
          createdAt: DateTime.utc(2026, 12, 20, 10, 0),
          updatedAt: DateTime.utc(2026, 12, 20, 10, 0),
        ),
      );
      await taskStorage.saveTasksForDate('2026-12-25', <TaskItem>[
        TaskItem(
          id: 'future-1',
          title: 'Submit term report',
          date: '2026-12-25',
          isDeadline: true,
          deadlineTime: '17:00',
          createdAt: DateTime.utc(2026, 12, 20, 10, 0),
          updatedAt: DateTime.utc(2026, 12, 20, 10, 0),
        ),
      ]);

      await tester.pumpWidget(
        QuireApp(
          taskStorage: taskStorage,
          recurringStorage: recurringStorage,
          pagesStorage: pagesStorage,
          preferencesService: prefs,
          logicalDateService: dateService,
          enableRolloverTimer: false,
        ),
      );
      await tester.pumpAndSettle();

      // Today screen default dark theme check.
      expect(find.text('Quire'), findsOneWidget);
      expect(find.text('2026-12-20'), findsOneWidget);
      expect(find.text('Repeats'), findsOneWidget);
      final appBefore = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(appBefore.themeMode, ThemeMode.dark);
      expect(QuireColors.dark.canvas, const Color(0xFF0D110F));

      // Navigate to Calendar & toggle Week view.
      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();
      expect(find.text('December'), findsOneWidget);
      await tester.tap(find.text('Week'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Month'));
      await tester.pumpAndSettle();

      // Use Global Search to jump straight to the future deadline date.
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'Submit term report',
      );
      await tester.pumpAndSettle();
      expect(find.text('2026-12-25'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Submit term report'),
        ).last,
      );
      await tester.pumpAndSettle();
      expect(find.text('Deadline 17:00'), findsOneWidget);

      // Use Global Search to jump straight to a Page and verify Read mode links.
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Algorithms');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Algorithms Notes'));
      await tester.pumpAndSettle();
      expect(find.text('Pages'), findsWidgets);
      await tester.tap(find.text('Read'));
      await tester.pumpAndSettle();
      expect(find.byType(SelectableText), findsOneWidget);

      // Theme toggle check.
      await tester.tap(find.text('Mist Forest'));
      await tester.pumpAndSettle();
      final appAfter = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(appAfter.themeMode, ThemeMode.light);
    });

    testWidgets('mobile: floating pill bottom nav and compact top bar render cleanly', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final dateService = LogicalDateService(
        clock: () => DateTime(2026, 12, 20, 12, 0),
      );
      await tester.pumpWidget(
        QuireApp(
          taskStorage: _InMemoryTaskStorage(logicalDateService: dateService),
          recurringStorage: _InMemoryRecurringStorage(),
          pagesStorage: _InMemoryPagesStorage(),
          preferencesService: _InMemoryPreferencesService(),
          logicalDateService: dateService,
          enableRolloverTimer: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Quire'), findsOneWidget);
      expect(find.byTooltip('Search'), findsOneWidget);
      expect(find.byTooltip('Academics'), findsOneWidget);
      expect(find.byTooltip('Calendar'), findsOneWidget);
      expect(find.byTooltip('Pages'), findsOneWidget);

      await tester.tap(find.byTooltip('Calendar'));
      await tester.pumpAndSettle();
      expect(find.text('looking ahead'), findsOneWidget);

      await tester.tap(find.byTooltip('Pages'));
      await tester.pumpAndSettle();
      expect(find.text('No pages yet'), findsOneWidget);
    });
  });
}
