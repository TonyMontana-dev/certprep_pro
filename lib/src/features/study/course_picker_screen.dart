import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../shared/async_value_view.dart';
import 'study_providers.dart';

/// Lists tracks and their courses.
class CoursePickerScreen extends ConsumerWidget {
  const CoursePickerScreen({super.key, required this.purpose});

  final StudyPurpose purpose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks = ref.watch(tracksWithCoursesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (purpose) {
          StudyPurpose.practice => 'Practice',
          StudyPurpose.flashcards => 'Flashcards',
        }),
      ),
      body: SafeArea(
        child: AsyncValueView(
          value: tracks,
          onRetry: () => ref.invalidate(tracksWithCoursesProvider),
          data: (tracks) {
            if (tracks.isEmpty) {
              return const EmptyMessage(
                icon: Icons.library_books_outlined,
                message: 'No question banks are installed.',
              );
            }
            return ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                for (final (:track, :courses) in tracks) ...[
                  _SectionHeader(track.title),
                  for (final course in courses)
                    ListTile(
                      title: Text(course.title),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          context.push(Routes.topics(purpose, course.id)),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}
