import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import 'theme_mode_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final mode = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Semantics(
              header: true,
              child: Text('Appearance', style: theme.textTheme.titleMedium),
            ),
            const SizedBox(height: 12),
            SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text('System'),
                  icon: Icon(Icons.brightness_auto_outlined),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text('Light'),
                  icon: Icon(Icons.light_mode_outlined),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  label: Text('Dark'),
                  icon: Icon(Icons.dark_mode_outlined),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (selection) =>
                  ref.read(themeModeProvider.notifier).select(selection.single),
            ),
            const SizedBox(height: 32),
            Semantics(
              header: true,
              child: Text('Content', style: theme.textTheme.titleMedium),
            ),
            const SizedBox(height: 4),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.library_books_outlined),
              title: const Text('Question banks'),
              subtitle: const Text('See, import and remove banks'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(Routes.banks),
            ),
            const SizedBox(height: 32),
            Semantics(
              header: true,
              child: Text('Privacy', style: theme.textTheme.titleMedium),
            ),
            const SizedBox(height: 8),
            Text(
              'CertPrep Pro works offline and needs no account. Your answers, '
              'bookmarks and settings are stored only on this device. The app '
              'has no ads or analytics and makes no network requests.',
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
