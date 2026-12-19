import 'dart:math';

import 'package:certprep_pro/src/app/app.dart';
import 'package:certprep_pro/src/app/providers.dart';
import 'package:certprep_pro/src/data/content/bundled_banks.dart';
import 'package:certprep_pro/src/data/db/app_database.dart';
import 'package:certprep_pro/src/data/repositories/drift_repositories.dart';
import 'package:certprep_pro/src/features/settings/theme_mode_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fixtures.dart';
import '../support/preloaded_asset_bundle.dart';

/// Flutter's accessibility guidelines on the main screens, in light and dark
/// mode: tap targets of at least 48×48 (Android) and 44×44 (iOS) points,
/// labelled tap targets, and WCAG text contrast.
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

  Future<void> expectGuidelines(WidgetTester tester) async {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  }

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('main screens meet guidelines in ${mode.name} mode', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await DriftSettingsRepository(db).write(themeModeSettingKey, mode.name);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            assetBundleProvider.overrideWithValue(assets),
            randomProvider.overrideWithValue(Random(1)),
          ],
          child: const CertPrepApp(),
        ),
      );
      await tester.pumpAndSettle();
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, mode);
      await expectGuidelines(tester); // home

      await tester.tap(find.text('Practice'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ISC2 Certified in Cybersecurity (CC)'));
      await tester.pumpAndSettle();
      await expectGuidelines(tester); // topics

      await tester.tap(find.text('Security Principles'));
      await tester.pumpAndSettle();
      await expectGuidelines(tester); // unanswered question

      final option = find.byKey(const ValueKey('option-a'));
      await tester.ensureVisible(option);
      await tester.tap(option);
      await tester.pumpAndSettle();
      await expectGuidelines(tester); // answered, with feedback colours

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      semantics.dispose();
    });
  }
}
