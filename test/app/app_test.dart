import 'dart:math';

import 'package:certprep_pro/src/app/app.dart';
import 'package:certprep_pro/src/app/providers.dart';
import 'package:certprep_pro/src/data/content/bundled_banks.dart';
import 'package:certprep_pro/src/data/db/app_database.dart';
import 'package:certprep_pro/src/features/settings/theme_mode_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fixtures.dart';
import '../support/preloaded_asset_bundle.dart';

const ccTitle = 'ISC2 Certified in Cybersecurity (CC)';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PreloadedAssetBundle assets;
  late AppDatabase db;

  setUpAll(() async {
    assets = await PreloadedAssetBundle.fromRootBundle(
      (key) => key.startsWith(bundledBanksFolder),
    );
  });

  setUp(() => db = memoryDatabase());
  tearDown(() => db.close());

  /// Starts the app on [db] with the real bundled banks.
  Future<void> pumpApp(
    WidgetTester tester, {
    List<Override> extra = const [],
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          assetBundleProvider.overrideWithValue(assets),
          randomProvider.overrideWithValue(Random(42)),
          ...extra,
        ],
        child: const CertPrepApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Removes the app so drift stream subscriptions close before the test ends.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  }

  Future<void> openCourse(WidgetTester tester, String destination) async {
    await tester.tap(find.text(destination));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ccTitle));
    await tester.pumpAndSettle();
  }

  testWidgets('imports the bundled banks and shows home', (tester) async {
    await pumpApp(tester);

    for (final label in ['Practice', 'Flashcards', 'Bookmarks', 'Progress']) {
      expect(find.text(label), findsOneWidget);
    }
    final courses = await db.select(db.courses).get();
    expect(courses.map((c) => c.id).toSet(), {
      'isc2-cc',
      'comptia-security-plus',
    });
    await unmount(tester);
  });

  testWidgets('runs a quick quiz end to end and saves every answer', (
    tester,
  ) async {
    await pumpApp(tester);
    await openCourse(tester, 'Practice');
    await tester.tap(find.text('Quick quiz'));
    await tester.pumpAndSettle();

    for (var i = 1; i <= 10; i++) {
      final button = i < 10 ? 'Next question' : 'See results';
      expect(find.text('Question $i of 10'), findsOneWidget);
      // Disabled until the question is answered.
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(find.text(button), findsOneWidget);

      final option = find.byKey(const ValueKey('option-a'));
      await tester.ensureVisible(option);
      await tester.tap(option);
      await tester.pumpAndSettle();

      // The feedback follows the options in a lazily built list; with long
      // options it starts off-screen, so scroll to it.
      final feedback = find.textContaining(
        RegExp(r'^(Correct|Incorrect\. The correct)'),
      );
      await tester.scrollUntilVisible(
        feedback,
        100,
        scrollable: find.byType(Scrollable).last,
      );
      expect(feedback, findsOneWidget);
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
    }

    expect(find.text('Results'), findsOneWidget);
    final answers = await db.select(db.answerEvents).get();
    expect(answers, hasLength(10));
    expect(answers.map((a) => a.questionId).toSet(), hasLength(10));
    final session = await db.select(db.studySessions).getSingle();
    expect(session.mode, 'quick');
    expect(session.plannedQuestions, 10);
    expect(session.finishedAt, isNotNull);

    final correct = answers.where((a) => a.isCorrect).length;
    expect(find.text('$correct of 10'), findsOneWidget);

    // Missed questions were bookmarked.
    final bookmarks = await db.select(db.bookmarks).get();
    expect(bookmarks, hasLength(10 - correct));

    await tester.tap(find.text('Back to home'));
    await tester.pumpAndSettle();
    expect(find.text('CertPrep Pro'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('an answered question cannot be answered again', (tester) async {
    await pumpApp(tester);
    await openCourse(tester, 'Practice');
    await tester.tap(find.text('Security Principles'));
    await tester.pumpAndSettle();

    for (final id in ['a', 'b']) {
      final option = find.byKey(ValueKey('option-$id'));
      await tester.ensureVisible(option);
      await tester.tap(option);
      await tester.pumpAndSettle();
    }
    expect(await db.select(db.answerEvents).get(), hasLength(1));
    await unmount(tester);
  });

  testWidgets('flashcards reveal the answer', (tester) async {
    await pumpApp(tester);
    await openCourse(tester, 'Flashcards');
    await tester.tap(find.text('All topics'));
    await tester.pumpAndSettle();

    // The deck holds every question of the course.
    final total = (await db.select(db.questions).get())
        .where((q) => q.id.startsWith('isc2-cc-'))
        .length;
    expect(find.text('Card 1 of $total'), findsOneWidget);
    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    expect(find.text('Answer'), findsOneWidget);
    expect(find.text('Show question'), findsOneWidget);

    await tester.tap(find.byTooltip('Next card'));
    await tester.pumpAndSettle();
    expect(find.text('Card 2 of $total'), findsOneWidget);
    expect(find.text('Show answer'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('bookmarking from a quiz shows up in bookmarks', (tester) async {
    await pumpApp(tester);
    await openCourse(tester, 'Practice');
    await tester.tap(find.text('Security Principles'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Bookmark question'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove bookmark'), findsOneWidget);
    expect(await db.select(db.bookmarks).get(), hasLength(1));

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bookmarks'));
    await tester.pumpAndSettle();
    expect(find.text('Remove'), findsOneWidget);

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No bookmarks yet'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('theme choice applies at once and is saved', (tester) async {
    await pumpApp(tester);
    MaterialApp app() => tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app().themeMode, ThemeMode.system);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(app().themeMode, ThemeMode.dark);
    final saved = await (db.select(
      db.appSettings,
    )..where((s) => s.key.equals(themeModeSettingKey))).getSingle();
    expect(saved.value, 'dark');
    await unmount(tester);
  });

  testWidgets('shows why startup failed and can retry', (tester) async {
    var attempts = 0;
    await pumpApp(
      tester,
      extra: [
        appStartupProvider.overrideWith((ref) async {
          attempts++;
          throw StateError('bank broken');
        }),
      ],
    );
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.textContaining('bank broken'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    await unmount(tester);
  });

  test('unknown stored theme values fall back to the system theme', () {
    expect(parseThemeMode(null), ThemeMode.system);
    expect(parseThemeMode('sepia'), ThemeMode.system);
    expect(parseThemeMode('light'), ThemeMode.light);
  });
}
