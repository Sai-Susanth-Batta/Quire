import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quire/main.dart';
import 'package:quire/models/note_page.dart';
import 'package:quire/models/pdf_book.dart';
import 'package:quire/models/recurring_rule.dart';
import 'package:quire/models/resource_link.dart';
import 'package:quire/models/search_result.dart';
import 'package:quire/models/subject_item.dart';
import 'package:quire/models/task_item.dart';
import 'package:quire/providers/academics_provider.dart';
import 'package:quire/providers/recurring_tasks_provider.dart';
import 'package:quire/providers/today_tasks_provider.dart';
import 'package:quire/services/global_search_service.dart';
import 'package:quire/services/link_parser.dart';
import 'package:quire/services/local_pages_storage.dart';
import 'package:quire/services/local_preferences_service.dart';
import 'package:quire/services/local_recurring_storage.dart';
import 'package:quire/services/local_subjects_storage.dart';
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

class _InMemorySubjectsStorage extends LocalSubjectsStorage {
  List<SubjectItem> _subjects = <SubjectItem>[];

  @override
  Future<List<SubjectItem>> loadSubjects() async =>
      List<SubjectItem>.of(_subjects);

  @override
  Future<void> saveSubjects(List<SubjectItem> subjects) async {
    _subjects = List<SubjectItem>.of(subjects);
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

  group('Models, LinkParser & GlobalSearchService', () {
    test('formats PdfBook progress and + Read prompt accurately', () {
      final nowUtc = DateTime.utc(2026, 12, 20, 10, 0);
      final book = PdfBook(
        id: 'b-1',
        subjectId: 's-1',
        title: 'K.N. King',
        fileName: 'kn_king.pdf',
        lastPageRead: 164,
        totalPages: 620,
        addedAt: nowUtc,
        updatedAt: nowUtc,
      );

      expect(book.pageIndicator, 'p. 164 / 620');
      expect(book.progress, closeTo(164 / 620, 0.001));
      expect(book.suggestedReadTask, 'Read K.N. King — pp. 164–');
    });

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
      expect(wedRule.matchesDate(DateTime(2026, 12, 16), '2026-12-16'), isTrue);
      expect(
        wedRule.matchesDate(DateTime(2026, 12, 17), '2026-12-17'),
        isFalse,
      );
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

    test('searches across pages, tasks, subjects, PDFs, and resource links', () {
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
      final subjects = <SubjectItem>[
        SubjectItem(
          id: 'sub-1',
          name: 'C Programming',
          books: <PdfBook>[
            PdfBook(
              id: 'b-king',
              subjectId: 'sub-1',
              title: 'K.N. King Pointers Guide',
              fileName: 'kn_king.pdf',
              lastPageRead: 164,
              totalPages: 620,
              addedAt: nowUtc,
              updatedAt: nowUtc,
            ),
          ],
          links: <ResourceLink>[
            ResourceLink(
              id: 'l-1',
              title: 'MIT Virtual Memory Lecture',
              url: 'https://ocw.mit.edu/vm',
              createdAt: nowUtc,
              updatedAt: nowUtc,
            ),
          ],
          createdAt: nowUtc,
          updatedAt: nowUtc,
        ),
        SubjectItem(
          id: 'sub-trashed',
          name: 'Trashed Virtual Memory Course',
          trashed: true,
          deletedAt: nowUtc,
          createdAt: nowUtc,
          updatedAt: nowUtc,
        ),
      ];

      final vmHits = search.search(
        rawQuery: 'virtual memory',
        pages: pages,
        tasks: tasks,
        subjects: subjects,
      );
      expect(vmHits.any((r) => r.kind == SearchResultKind.page), isTrue);
      expect(vmHits.any((r) => r.kind == SearchResultKind.task), isTrue);
      expect(vmHits.any((r) => r.badge == 'Link' && r.subjectId == 'sub-1'), isTrue);
      expect(vmHits.any((r) => r.subjectId == 'sub-trashed'), isFalse);

      final pdfHits = search.search(
        rawQuery: 'K.N. King',
        pages: pages,
        tasks: tasks,
        subjects: subjects,
      );
      expect(pdfHits.single.badge, 'PDF');
      expect(pdfHits.single.subjectId, 'sub-1');
    });
  });

  group('Local disk storage round-trips', () {
    late Directory tempDir;
    late LogicalDateService dateService;
    late LocalTaskStorage storage;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('quire_phase3_test_');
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

    test('persists subjects, imports PDF locally, updates progress, and safe-trashes', () async {
      final subjectsStorage = LocalSubjectsStorage(baseDirectory: tempDir);
      final provider = AcademicsProvider(storage: subjectsStorage);
      await provider.initialize();

      final subject = await provider.createSubject(
        name: 'Linear Algebra',
        code: 'MATH-204',
      );
      expect(subject, isNotNull);

      final sampleSource = File('${tempDir.path}${Platform.pathSeparator}strang.pdf');
      await sampleSource.writeAsBytes(<int>[0x25, 0x50, 0x44, 0x46]);

      final book = await provider.addPdfFromFile(
        subjectId: subject!.id,
        sourcePath: sampleSource.path,
        originalName: 'Gilbert_Strang.pdf',
        initialTotalPages: 500,
      );
      expect(book, isNotNull);
      expect(book!.title, 'Gilbert Strang');

      final copiedFile = await provider.resolvePdfFile(book);
      expect(await copiedFile.exists(), isTrue);

      await provider.updateReadingProgress(
        subjectId: subject.id,
        bookId: book.id,
        lastPageRead: 120,
        totalPages: 500,
      );
      await provider.addLink(
        subject.id,
        title: '3Blue1Brown Essence',
        url: 'www.youtube.com/playlist',
      );

      await provider.toggleArchiveSubject(subject.id);
      expect(provider.activeSubjects, isEmpty);
      expect(provider.archivedSubjects.length, 1);

      // Safe delete sets trashed/deletedAt while keeping local PDF folder intact.
      await provider.trashSubject(subject.id);
      expect(provider.allVisibleSubjects, isEmpty);
      expect(await copiedFile.exists(), isTrue);

      final reloaded = await subjectsStorage.loadSubjects();
      expect(reloaded.single.trashed, isTrue);
      expect(reloaded.single.deletedAt, isNotNull);
      expect(reloaded.single.books.single.lastPageRead, 120);
      expect(reloaded.single.links.single.url, 'https://www.youtube.com/playlist');

      provider.dispose();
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

      final today2 = TodayTasksProvider(
        storage: storage,
        logicalDateService: dateService,
        enableRolloverTimer: false,
        onExcludeRecurringDate: recurring.excludeDate,
      );
      await today2.initialize(initialRules: recurring.rules);
      expect(today2.todayTasks.length, 1);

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
      expect(loaded.first.title, 'Compiler Design');

      final rawFile = File(
        '${tempDir.path}${Platform.pathSeparator}pages${Platform.pathSeparator}raw-note.md',
      );
      await rawFile.writeAsString('# Quick Idea\nCheck https://dart.dev');
      final withRaw = await pagesStorage.loadAllPages();
      expect(withRaw.any((p) => p.title == 'Quick Idea'), isTrue);
    });
  });

  group('QuireApp Phase 3 end-to-end UI', () {
    testWidgets('desktop: Academics PDF card, + Read task to Today, and Search jump', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final dateService = LogicalDateService(
        clock: () => DateTime(2026, 12, 20, 12, 0),
      );
      final subjectsStorage = _InMemorySubjectsStorage();
      final nowUtc = DateTime.utc(2026, 12, 20, 10, 0);
      await subjectsStorage.saveSubjects(<SubjectItem>[
        SubjectItem(
          id: 'sub-c',
          name: 'Systems Programming',
          code: 'CS-210',
          books: <PdfBook>[
            PdfBook(
              id: 'book-king',
              subjectId: 'sub-c',
              title: 'K.N. King',
              fileName: 'kn_king.pdf',
              lastPageRead: 164,
              totalPages: 620,
              addedAt: nowUtc,
              updatedAt: nowUtc,
            ),
          ],
          links: <ResourceLink>[
            ResourceLink(
              id: 'link-1',
              title: 'Course Syllabus',
              url: 'https://example.edu/syllabus',
              createdAt: nowUtc,
              updatedAt: nowUtc,
            ),
          ],
          createdAt: nowUtc,
          updatedAt: nowUtc,
        ),
      ]);

      await tester.pumpWidget(
        QuireApp(
          taskStorage: _InMemoryTaskStorage(logicalDateService: dateService),
          recurringStorage: _InMemoryRecurringStorage(),
          pagesStorage: _InMemoryPagesStorage(),
          subjectsStorage: subjectsStorage,
          preferencesService: _InMemoryPreferencesService(),
          logicalDateService: dateService,
          enableRolloverTimer: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(QuireColors.dark.canvas, const Color(0xFF0D110F));

      // Jump straight to Academics via Global Search for a PDF title.
      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'K.N. King');
      await tester.pumpAndSettle();
      expect(find.text('PDF'), findsOneWidget);
      await tester.tap(
        find
            .descendant(
              of: find.byType(Dialog),
              matching: find.text('K.N. King'),
            )
            .last,
      );
      await tester.pumpAndSettle();

      expect(find.text('p. 164 / 620'), findsOneWidget);
      expect(find.text('Course Syllabus'), findsOneWidget);
      expect(find.text('Resume'), findsOneWidget);

      // Tap + Read and add pre-filled reading task onto Today.
      await tester.tap(find.text('+ Read'));
      await tester.pumpAndSettle();
      expect(find.text('Add reading task to Today'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField).last,
        'Read K.N. King — pp. 164–180',
      );
      await tester.tap(find.text('Add to Today'));
      await tester.pumpAndSettle();

      // Switch to Today and verify the reading task appeared.
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(find.text('Read K.N. King — pp. 164–180'), findsOneWidget);
    });

    testWidgets('mobile: floating pill bottom nav opens Academics cleanly', (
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
          subjectsStorage: _InMemorySubjectsStorage(),
          preferencesService: _InMemoryPreferencesService(),
          logicalDateService: dateService,
          enableRolloverTimer: false,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Academics'));
      await tester.pumpAndSettle();
      expect(find.text('study hub'), findsOneWidget);
      expect(find.text('No subjects yet'), findsOneWidget);
    });
  });
}
