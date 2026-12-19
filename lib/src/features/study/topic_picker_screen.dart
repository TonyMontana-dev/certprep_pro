import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../domain/catalog.dart';
import '../../domain/progress.dart';
import '../../shared/async_value_view.dart';
import '../practice/quiz_controller.dart';
import 'study_providers.dart';

/// Lists a course's topics. For practice it also offers the whole course or a
/// short random quiz; for flashcards, the whole course as one deck.
class TopicPickerScreen extends ConsumerWidget {
  const TopicPickerScreen({
    super.key,
    required this.purpose,
    required this.courseId,
  });

  final StudyPurpose purpose;
  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = ref.watch(courseProvider(courseId));
    final topics = ref.watch(topicsWithCountsProvider(courseId));
    return Scaffold(
      appBar: AppBar(title: Text(course.value?.title ?? '')),
      body: SafeArea(
        child: AsyncValueView(
          value: topics,
          onRetry: () => ref.invalidate(topicsWithCountsProvider(courseId)),
          data: (topics) {
            if ((course.hasValue && course.value == null) || topics.isEmpty) {
              return const EmptyMessage(
                icon: Icons.search_off,
                message: 'This course has no questions.',
              );
            }
            final total = topics.fold(0, (sum, t) => sum + t.questionCount);
            return ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                ..._courseActions(context, total),
                const Divider(height: 24),
                Semantics(
                  header: true,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                    child: Text(
                      'Topics',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ),
                for (final (:topic, :questionCount) in topics)
                  ListTile(
                    title: Text(topic.title),
                    subtitle: Text(_questions(questionCount)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(
                      _location((courseId: courseId, topicId: topic.id)),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _courseActions(BuildContext context, int total) {
    final wholeCourse = (courseId: courseId, topicId: null);
    return switch (purpose) {
      StudyPurpose.practice => [
        ListTile(
          leading: const Icon(Icons.list_alt),
          title: const Text('Practice all topics'),
          subtitle: Text(_questions(total)),
          onTap: () =>
              context.push(Routes.quiz(wholeCourse, StudyMode.practice)),
        ),
        ListTile(
          leading: const Icon(Icons.bolt),
          title: const Text('Quick quiz'),
          subtitle: Text(
            '${total < quickQuizLength ? total : quickQuizLength} random '
            'questions from all topics',
          ),
          onTap: () => context.push(Routes.quiz(wholeCourse, StudyMode.quick)),
        ),
      ],
      StudyPurpose.flashcards => [
        ListTile(
          leading: const Icon(Icons.style),
          title: const Text('All topics'),
          subtitle: Text(_cards(total)),
          onTap: () => context.push(Routes.flashcards(wholeCourse)),
        ),
      ],
    };
  }

  String _location(StudyScope scope) => switch (purpose) {
    StudyPurpose.practice => Routes.quiz(scope, StudyMode.practice),
    StudyPurpose.flashcards => Routes.flashcards(scope),
  };

  String _questions(int n) => n == 1 ? '1 question' : '$n questions';
  String _cards(int n) => n == 1 ? '1 card' : '$n cards';
}
