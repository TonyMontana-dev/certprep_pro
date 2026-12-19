import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/catalog.dart';
import '../../shared/async_value_view.dart';
import '../../shared/draft_label.dart';
import 'bookmark_providers.dart';

class BookmarksScreen extends ConsumerWidget {
  const BookmarksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final questions = ref.watch(bookmarkedQuestionsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Bookmarks')),
      body: SafeArea(
        child: AsyncValueView(
          value: questions,
          onRetry: () => ref.invalidate(bookmarkedQuestionsProvider),
          data: (questions) => questions.isEmpty
              ? const EmptyMessage(
                  icon: Icons.bookmark_outline,
                  message:
                      'No bookmarks yet. Questions you miss in practice '
                      'are added here, and you can save any question.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: questions.length,
                  itemBuilder: (context, i) => _BookmarkCard(
                    key: ValueKey(questions[i].id),
                    question: questions[i],
                  ),
                ),
        ),
      ),
    );
  }
}

class _BookmarkCard extends ConsumerWidget {
  const _BookmarkCard({super.key, required this.question});

  final Question question;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final answer = question.correctOption;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (question.isDraft) const DraftLabel(),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(question.stem, style: theme.textTheme.titleMedium),
            ),
            const SizedBox(height: 8),
            Text('Answer: ${answer.text}', style: theme.textTheme.bodyLarge),
            for (final text in [answer.explanation, question.explanation])
              if (text != null) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    text,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _remove(context, ref),
                icon: const Icon(Icons.bookmark_remove_outlined),
                label: const Text('Remove'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(bookmarkRepositoryProvider);
    final clock = ref.read(clockProvider);
    final messenger = ScaffoldMessenger.of(context);
    await repo.remove(question.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Bookmark removed'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => repo.add(question.id, at: clock()),
          ),
        ),
      );
  }
}
