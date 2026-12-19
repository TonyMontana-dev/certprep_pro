import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/progress.dart';
import '../../shared/async_value_view.dart';
import '../../shared/format.dart';

final topicStatsProvider = StreamProvider.autoDispose<List<TopicStats>>(
  (ref) => ref.watch(progressRepositoryProvider).watchTopicStats(),
);

class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(topicStatsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: SafeArea(
        child: AsyncValueView(
          value: stats,
          onRetry: () => ref.invalidate(topicStatsProvider),
          data: (stats) => stats.isEmpty
              ? const EmptyMessage(
                  icon: Icons.insights_outlined,
                  message: 'No answers yet. Practise to see your progress.',
                )
              : _StatsList(stats: stats),
        ),
      ),
    );
  }
}

class _StatsList extends StatelessWidget {
  const _StatsList({required this.stats});

  final List<TopicStats> stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totals = StatsTotals.of(stats);
    final byCourse = <String, List<TopicStats>>{};
    for (final s in stats) {
      byCourse.putIfAbsent(s.courseTitle, () => []).add(s);
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Overall', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  '${totals.correct} of ${totals.answered} correct · '
                  '${formatPercent(totals.accuracy)}',
                  style: theme.textTheme.bodyLarge,
                ),
                Text(
                  'Time answering: ${formatDuration(totals.totalResponseTime)}',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
        for (final MapEntry(key: course, value: topics)
            in byCourse.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
            child: Semantics(
              header: true,
              child: Text(course, style: theme.textTheme.titleMedium),
            ),
          ),
          for (final topic in topics) _TopicRow(stats: topic),
        ],
      ],
    );
  }
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({required this.stats});

  final TopicStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final percent = formatPercent(stats.accuracy);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    stats.topicTitle,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
                const SizedBox(width: 12),
                Text(percent, style: theme.textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: 6),
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: stats.accuracy ?? 0,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${stats.correct} of ${stats.answered} correct',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
