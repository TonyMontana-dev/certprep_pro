import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/content/bank_sync.dart';
import '../data/content/bundled_banks.dart';
import '../data/db/app_database.dart';
import '../data/repositories/drift_bank_repository.dart';
import '../data/repositories/drift_repositories.dart';
import '../domain/banks.dart';
import '../domain/repositories.dart';

/// The on-device database, closed when the app's provider scope is disposed.
/// Tests override it with an in-memory database.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.onDevice();
  ref.onDispose(db.close);
  return db;
});

/// Source of bundled assets; tests may override it.
final assetBundleProvider = Provider<AssetBundle>((ref) => rootBundle);

/// Current time; tests override it for predictable timestamps.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Randomness for shuffling; tests override it with a seeded [Random].
final randomProvider = Provider<Random>((ref) => Random());

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => DriftCatalogRepository(ref.watch(appDatabaseProvider)),
);

final questionRepositoryProvider = Provider<QuestionRepository>(
  (ref) => DriftQuestionRepository(ref.watch(appDatabaseProvider)),
);

final progressRepositoryProvider = Provider<ProgressRepository>(
  (ref) => DriftProgressRepository(ref.watch(appDatabaseProvider)),
);

final bookmarkRepositoryProvider = Provider<BookmarkRepository>(
  (ref) => DriftBookmarkRepository(ref.watch(appDatabaseProvider)),
);

final bankRepositoryProvider = Provider<BankRepository>(
  (ref) => DriftBankRepository(
    ref.watch(appDatabaseProvider),
    clock: ref.watch(clockProvider),
  ),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => DriftSettingsRepository(ref.watch(appDatabaseProvider)),
);

/// Imports bundled banks that changed since the last launch. The app shows
/// its screens only after this completes.
final appStartupProvider = FutureProvider<void>((ref) async {
  final files = await loadBundledBanks(ref.watch(assetBundleProvider));
  await BankSync(
    ref.watch(appDatabaseProvider),
    clock: ref.watch(clockProvider),
  ).syncBundled(files);
});
