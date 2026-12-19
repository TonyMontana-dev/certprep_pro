import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../domain/progress.dart';
import '../../shared/async_value_view.dart';
import '../../shared/format.dart';
import '../study/study_providers.dart';

final sessionSummaryProvider = FutureProvider.autoDispose
    .family<SessionSummary?, int>(
      (ref, id) => ref.watch(progressRepositoryProvider).sessionSummary(id),
    );

/// Results of one session, read back from the database.
class SummaryScreen extends ConsumerWidget {
  const SummaryScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(sessionSummaryProvider(sessionId));
    return Scaffold(
      appBar: AppBar(title: const Text('Results')),
      body: SafeArea(
        child: AsyncValueView(
          value: summary,
          onRetry: () => ref.invalidate(sessionSummaryProvider(sessionId)),
          data: (summary) => summary == null
              ? const EmptyMessage(
                  icon: Icons.search_off,
                  message: 'These results no longer exist.',
                )
              : _Results(summary: summary),
        ),
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({required this.summary});

  final SessionSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final title = ref
        .watch(
          scopeTitleProvider((
            courseId: summary.courseId,
            topicId: summary.topicId,
          )),
        )
        .value;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (title != null) Text(title, style: theme.textTheme.titleMedium),
        const SizedBox(height: 16),
        Semantics(
          label: 'Score ${formatPercent(summary.accuracy)}',
          excludeSemantics: true,
          child: Text(
            formatPercent(summary.accuracy),
            style: theme.textTheme.displayMedium,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 16),
        _Row('Correct', '${summary.correct} of ${summary.answered}'),
        if (summary.answered < summary.plannedQuestions)
          _Row(
            'Answered',
            '${summary.answered} of ${summary.plannedQuestions}',
          ),
        _Row('Time answering', formatDuration(summary.totalResponseTime)),
        const SizedBox(height: 24),
        if (summary.correct < summary.answered)
          Text(
            'Questions you missed were added to your bookmarks.',
            style: theme.textTheme.bodyMedium,
          ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => context.go(Routes.home),
          child: const Text('Back to home'),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        trailing: Text(value, style: Theme.of(context).textTheme.titleMedium),
      ),
    );
  }
}
