import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../domain/catalog.dart';
import '../../domain/quiz.dart';
import '../../shared/async_value_view.dart';
import '../../shared/draft_label.dart';
import '../bookmarks/bookmark_providers.dart';
import '../study/study_providers.dart';
import 'quiz_controller.dart';

class QuizScreen extends ConsumerWidget {
  const QuizScreen({super.key, required this.request});

  final QuizRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = quizControllerProvider(request);
    final state = ref.watch(provider);
    final title = ref.watch(scopeTitleProvider(request.scope)).value;
    return Scaffold(
      appBar: AppBar(
        title: Text(title ?? ''),
        actions: [
          if (state.value case final view?)
            _BookmarkButton(questionId: view.quiz.current.question.id),
        ],
      ),
      body: SafeArea(
        child: AsyncValueView(
          value: state,
          onRetry: () => ref.invalidate(provider),
          data: (view) => _QuizBody(
            view: view,
            onAnswer: (optionId) => _answer(context, ref, optionId),
            onNext: () => ref.read(provider.notifier).next(),
            onFinish: () => _finish(context, ref),
          ),
        ),
      ),
    );
  }

  Future<void> _answer(
    BuildContext context,
    WidgetRef ref,
    String optionId,
  ) async {
    try {
      await ref.read(quizControllerProvider(request).notifier).answer(optionId);
    } on Exception catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save your answer: $e')));
    }
  }

  Future<void> _finish(BuildContext context, WidgetRef ref) async {
    final int sessionId;
    try {
      sessionId = await ref
          .read(quizControllerProvider(request).notifier)
          .finish();
    } on Exception catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not finish the quiz: $e')));
      return;
    }
    if (!context.mounted) return;
    context.pushReplacement(Routes.summary(sessionId));
  }
}

class _QuizBody extends StatelessWidget {
  const _QuizBody({
    required this.view,
    required this.onAnswer,
    required this.onNext,
    required this.onFinish,
  });

  final QuizViewState view;
  final ValueChanged<String> onAnswer;
  final VoidCallback onNext;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiz = view.quiz;
    final item = quiz.current;
    final position = 'Question ${quiz.index + 1} of ${quiz.length}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(
          value: (quiz.index + (quiz.isCurrentAnswered ? 1 : 0)) / quiz.length,
          // Announced as a percentage; the "Question X of N" text below
          // gives the position.
          semanticsLabel: 'Quiz progress',
        ),
        Expanded(
          child: ListView(
            // A new key per question resets the scroll position.
            key: ValueKey(item.question.id),
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                position,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              if (item.question.isDraft) const DraftLabel(),
              Semantics(
                header: true,
                child: Text(
                  item.question.stem,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 16),
              for (final (i, option) in item.options.indexed)
                _OptionTile(
                  key: ValueKey('option-${option.id}'),
                  label: String.fromCharCode(0x41 + i),
                  option: option,
                  state: _optionState(quiz, option),
                  onTap: quiz.isCurrentAnswered
                      ? null
                      : () => onAnswer(option.id),
                ),
              if (quiz.isCurrentAnswered) _Feedback(quiz: quiz),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: FilledButton(
            onPressed: !quiz.isCurrentAnswered
                ? null
                : quiz.isLast
                ? onFinish
                : onNext,
            child: Text(quiz.isLast ? 'See results' : 'Next question'),
          ),
        ),
      ],
    );
  }

  _OptionState _optionState(QuizState quiz, AnswerOption option) {
    if (!quiz.isCurrentAnswered) return _OptionState.open;
    final selected = quiz.selectedOptionId == option.id;
    if (option.isCorrect) {
      return selected ? _OptionState.chosenCorrect : _OptionState.correct;
    }
    return selected ? _OptionState.chosenIncorrect : _OptionState.other;
  }
}

enum _OptionState { open, chosenCorrect, correct, chosenIncorrect, other }

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    super.key,
    required this.label,
    required this.option,
    required this.state,
    required this.onTap,
  });

  final String label;
  final AnswerOption option;
  final _OptionState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AnswerColors.of(context);
    final (
      Color? background,
      Color? foreground,
      IconData? icon,
      String? note,
    ) = switch (state) {
      _OptionState.chosenCorrect => (
        colors.correctContainer,
        colors.onCorrectContainer,
        Icons.check_circle,
        'Your answer, correct',
      ),
      _OptionState.correct => (
        colors.correctContainer,
        colors.onCorrectContainer,
        Icons.check_circle_outline,
        'Correct answer',
      ),
      _OptionState.chosenIncorrect => (
        colors.incorrectContainer,
        colors.onIncorrectContainer,
        Icons.cancel,
        'Your answer, incorrect',
      ),
      _OptionState.open || _OptionState.other => (null, null, null, null),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      // One screen-reader node: "Option A, Correct answer, <text>".
      child: MergeSemantics(
        child: Semantics(
          button: onTap != null,
          label: note == null ? 'Option $label' : 'Option $label, $note',
          child: Card(
            margin: EdgeInsets.zero,
            color: background,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      ExcludeSemantics(
                        child: CircleAvatar(
                          radius: 14,
                          child: Text(label, style: theme.textTheme.labelLarge),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          option.text,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: foreground,
                          ),
                        ),
                      ),
                      if (icon != null) ...[
                        const SizedBox(width: 8),
                        ExcludeSemantics(child: Icon(icon, color: foreground)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback({required this.quiz});

  final QuizState quiz;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final question = quiz.current.question;
    final correct = quiz.isCurrentCorrect!;
    final selected = question.optionById(quiz.selectedOptionId!)!;
    final correctLabel = String.fromCharCode(
      0x41 + quiz.current.options.indexWhere((o) => o.isCorrect),
    );
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              correct
                  ? 'Correct'
                  : 'Incorrect. The correct answer is $correctLabel.',
              style: theme.textTheme.titleMedium,
            ),
            if (!correct && selected.explanation != null) ...[
              const SizedBox(height: 8),
              Text(selected.explanation!, style: theme.textTheme.bodyMedium),
            ],
            if (question.correctOption.explanation != null) ...[
              const SizedBox(height: 8),
              Text(
                question.correctOption.explanation!,
                style: theme.textTheme.bodyMedium,
              ),
            ],
            if (question.explanation != null) ...[
              const SizedBox(height: 8),
              Text(question.explanation!, style: theme.textTheme.bodyMedium),
            ],
            if (!correct) ...[
              const SizedBox(height: 8),
              Text(
                'Added to your bookmarks for review.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BookmarkButton extends ConsumerWidget {
  const _BookmarkButton({required this.questionId});

  final String questionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved =
        ref.watch(bookmarkedIdsProvider).value?.contains(questionId) ?? false;
    return IconButton(
      tooltip: saved ? 'Remove bookmark' : 'Bookmark question',
      isSelected: saved,
      icon: const Icon(Icons.bookmark_add_outlined),
      selectedIcon: const Icon(Icons.bookmark_added),
      onPressed: () => toggleBookmark(ref, questionId, saved: saved),
    );
  }
}
