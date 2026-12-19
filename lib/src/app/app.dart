import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/settings/theme_mode_controller.dart';
import '../shared/async_value_view.dart';
import 'providers.dart';
import 'router.dart';
import 'theme.dart';

class CertPrepApp extends ConsumerWidget {
  const CertPrepApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'CertPrep Pro',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider).value ?? ThemeMode.system,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => _StartupGate(child: child!),
    );
  }
}

/// Shows the app once bundled banks are imported, or why that failed.
class _StartupGate extends ConsumerWidget {
  const _StartupGate({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final startup = ref.watch(appStartupProvider);
    if (startup.hasValue) return child;
    return Scaffold(
      body: SafeArea(
        child: startup.hasError
            ? ErrorMessage(
                error: startup.error!,
                onRetry: () => ref.invalidate(appStartupProvider),
              )
            : const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading question banks',
                ),
              ),
      ),
    );
  }
}
