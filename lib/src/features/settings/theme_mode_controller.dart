import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';

/// Settings key for the theme choice.
const String themeModeSettingKey = 'theme_mode';

/// Parses a stored theme choice, falling back to following the system.
ThemeMode parseThemeMode(String? stored) =>
    ThemeMode.values.asNameMap()[stored] ?? ThemeMode.system;

/// The user's theme choice: follow the system (default), light or dark.
final themeModeProvider = AsyncNotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

final class ThemeModeController extends AsyncNotifier<ThemeMode> {
  @override
  Future<ThemeMode> build() async => parseThemeMode(
    await ref.watch(settingsRepositoryProvider).read(themeModeSettingKey),
  );

  Future<void> select(ThemeMode mode) async {
    state = AsyncData(mode);
    await ref
        .read(settingsRepositoryProvider)
        .write(themeModeSettingKey, mode.name);
  }
}
