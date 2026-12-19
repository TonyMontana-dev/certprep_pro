import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:certprep_pro/src/app/app.dart';
import 'package:certprep_pro/src/app/providers.dart';
import 'package:certprep_pro/src/data/content/bundled_banks.dart';
import 'package:certprep_pro/src/data/db/app_database.dart';
import 'package:certprep_pro/src/features/banks/bank_providers.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fixtures.dart';
import '../support/preloaded_asset_bundle.dart';

const myBank = '''
---
formatVersion: 2
track: certifications
trackTitle: Certifications
course: mine
courseTitle: My Course
---

## Basics {#mine.basics}

### mine-0001 [draft]
A draft question?

- [x] Right
  Because it is.
- [ ] Wrong

### mine-0002
A reviewed question?

- [ ] Wrong
- [x] Right
''';

XFile memoryFile(String name, String content) =>
    XFile.fromData(Uint8List.fromList(utf8.encode(content)), path: name);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PreloadedAssetBundle assets;
  late AppDatabase db;
  XFile? nextPick;

  setUpAll(() async {
    assets = await PreloadedAssetBundle.fromRootBundle(
      (key) => key.startsWith(bundledBanksFolder),
    );
  });
  setUp(() {
    db = memoryDatabase();
    nextPick = null;
  });
  tearDown(() => db.close());

  Future<void> openBanks(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          assetBundleProvider.overrideWithValue(assets),
          randomProvider.overrideWithValue(Random(1)),
          bankFilePickerProvider.overrideWithValue(() async => nextPick),
        ],
        child: const CertPrepApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Question banks'));
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  }

  testWidgets('lists the built-in banks', (tester) async {
    await openBanks(tester);
    expect(find.text('ISC2 Certified in Cybersecurity (CC)'), findsOneWidget);
    expect(find.text('CompTIA Security+'), findsOneWidget);
    expect(find.textContaining('Built in'), findsNWidgets(2));
    // Built-in banks cannot be removed.
    expect(find.byIcon(Icons.delete_outline), findsNothing);
    await unmount(tester);
  });

  testWidgets('imports a Markdown bank after showing what it contains', (
    tester,
  ) async {
    await openBanks(tester);
    nextPick = memoryFile('mine.md', myBank);
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();

    expect(find.text('Import "My Course"?'), findsOneWidget);
    expect(find.text('Certifications · 1 topic · 2 questions'), findsOneWidget);
    expect(find.text('1 is marked as not reviewed yet.'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Import'));
    await tester.pumpAndSettle();

    expect(find.text('Imported "My Course".'), findsOneWidget);
    expect(find.text('My Course'), findsOneWidget);
    expect(find.textContaining('Imported mine.md on'), findsOneWidget);
    expect(find.textContaining('1 not reviewed yet'), findsOneWidget);

    // The new course is offered for practice, and drafts are labelled.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Practice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My Course'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Practice all topics'));
    await tester.pumpAndSettle();
    final draftShown = find
        .text('Draft: not reviewed yet')
        .evaluate()
        .isNotEmpty;
    final stem = draftShown ? 'A draft question?' : 'A reviewed question?';
    expect(find.text(stem), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('re-importing the same file changes nothing', (tester) async {
    await openBanks(tester);
    nextPick = memoryFile('mine.md', myBank);
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Import'));
    await tester.pumpAndSettle();

    nextPick = memoryFile('mine.md', myBank);
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    expect(find.text('"My Course" is already up to date.'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('shows every problem of an invalid bank, with line numbers', (
    tester,
  ) async {
    await openBanks(tester);
    nextPick = memoryFile(
      'broken.md',
      myBank.replaceFirst(
        '- [ ] Wrong\n\n### mine-0002',
        '- [x] Wrong\n\n### mine-0002',
      ),
    );
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();

    expect(find.text("Can't import broken.md"), findsOneWidget);
    expect(
      find.text('line 11: options: expected exactly 1 correct option, found 2'),
      findsOneWidget,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('My Course'), findsNothing);
    await unmount(tester);
  });

  testWidgets('rejects files that are not banks', (tester) async {
    await openBanks(tester);
    nextPick = memoryFile('notes.txt', 'hello');
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        '"notes.txt" is not a question bank. Choose a .json or .md file.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    nextPick = XFile.fromData(
      Uint8List.fromList([0xC3, 0x28]), // invalid UTF-8
      path: 'bad.json',
    );
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    expect(find.text('"bad.json" is not UTF-8 text.'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('refuses to replace a built-in course', (tester) async {
    await openBanks(tester);
    nextPick = memoryFile(
      'copy.md',
      myBank
          .replaceAll('course: mine', 'course: isc2-cc')
          .replaceAll('mine', 'isc2-cc'),
    );
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    expect(find.text("Can't import this bank"), findsOneWidget);
    expect(find.textContaining('built into the app'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('removes an imported bank after confirmation', (tester) async {
    await openBanks(tester);
    nextPick = memoryFile('mine.md', myBank);
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Import'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Remove My Course'));
    await tester.pumpAndSettle();
    expect(find.text('Remove "My Course"?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
    await tester.pumpAndSettle();

    expect(find.text('Removed "My Course".'), findsOneWidget);
    expect(find.text('My Course'), findsNothing);
    expect(
      (await db.select(db.courses).get()).map((c) => c.id),
      isNot(contains('mine')),
    );
    await unmount(tester);
  });

  testWidgets('the banks screen meets accessibility guidelines', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openBanks(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await unmount(tester);
    semantics.dispose();
  });

  test('files over the size limit are refused before reading', () async {
    final file = XFile.fromData(
      Uint8List(0),
      path: 'huge.json',
      length: maxBankFileBytes + 1,
    );
    await expectLater(
      readBankFile(file),
      throwsA(
        isA<BankFileException>().having(
          (e) => e.message,
          'message',
          '"huge.json" is 5.0 MB; the limit is 5 MB.',
        ),
      ),
    );
  });
}
