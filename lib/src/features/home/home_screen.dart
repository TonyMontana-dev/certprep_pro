import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('CertPrep Pro'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(Routes.settings),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _Destination(
              icon: Icons.quiz_outlined,
              title: 'Practice',
              subtitle: 'Answer questions and read the explanations',
              location: Routes.courses(StudyPurpose.practice),
            ),
            _Destination(
              icon: Icons.style_outlined,
              title: 'Flashcards',
              subtitle: 'Recall answers, then check them',
              location: Routes.courses(StudyPurpose.flashcards),
            ),
            const _Destination(
              icon: Icons.bookmark_outline,
              title: 'Bookmarks',
              subtitle: 'Saved questions and questions you missed',
              location: Routes.bookmarks,
            ),
            const _Destination(
              icon: Icons.insights_outlined,
              title: 'Progress',
              subtitle: 'Accuracy by topic',
              location: Routes.progress,
            ),
            const SizedBox(height: 24),
            Text(
              'Works offline. Your study data stays on this device.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _Destination extends StatelessWidget {
  const _Destination({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.location,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String location;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(location),
      ),
    );
  }
}
