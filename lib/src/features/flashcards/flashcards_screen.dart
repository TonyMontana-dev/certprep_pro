import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/catalog.dart';
import '../../shared/async_value_view.dart';
import '../../shared/draft_label.dart';
import '../study/study_providers.dart';

final flashcardsProvider = FutureProvider.autoDispose
    .family<List<Question>, StudyScope>(
      (ref, scope) => ref.watch(questionRepositoryProvider).questions(scope),
    );

/// Shows each question's stem; revealing the card shows the correct answer and
/// the explanation.
class FlashcardsScreen extends ConsumerWidget {
  const FlashcardsScreen({super.key, required this.scope});

  final StudyScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = ref.watch(flashcardsProvider(scope));
    final title = ref.watch(scopeTitleProvider(scope)).value;
    return Scaffold(
      appBar: AppBar(title: Text(title ?? '')),
      body: SafeArea(
        child: AsyncValueView(
          value: cards,
          onRetry: () => ref.invalidate(flashcardsProvider(scope)),
          data: (cards) => cards.isEmpty
              ? const EmptyMessage(
                  icon: Icons.style_outlined,
                  message: 'There are no cards here yet.',
                )
              : _Deck(cards: cards),
        ),
      ),
    );
  }
}

class _Deck extends StatefulWidget {
  const _Deck({required this.cards});

  final List<Question> cards;

  @override
  State<_Deck> createState() => _DeckState();
}

class _DeckState extends State<_Deck> {
  int _index = 0;
  bool _revealed = false;

  void _go(int index) => setState(() {
    _index = index;
    _revealed = false;
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final card = widget.cards[_index];
    final isFirst = _index == 0;
    final isLast = _index == widget.cards.length - 1;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Card ${_index + 1} of ${widget.cards.length}',
            style: theme.textTheme.labelLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => setState(() => _revealed = !_revealed),
                child: SingleChildScrollView(
                  key: ValueKey('${card.id}-$_revealed'),
                  padding: const EdgeInsets.all(20),
                  child: Semantics(
                    liveRegion: _revealed,
                    child: _revealed
                        ? _Back(question: card)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (card.isDraft) const DraftLabel(),
                              Text(
                                card.stem,
                                style: theme.textTheme.titleLarge,
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              IconButton.outlined(
                tooltip: 'Previous card',
                onPressed: isFirst ? null : () => _go(_index - 1),
                icon: const Icon(Icons.arrow_back),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => setState(() => _revealed = !_revealed),
                  child: Text(_revealed ? 'Show question' : 'Show answer'),
                ),
              ),
              const SizedBox(width: 12),
              IconButton.outlined(
                tooltip: 'Next card',
                onPressed: isLast ? null : () => _go(_index + 1),
                icon: const Icon(Icons.arrow_forward),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Back extends StatelessWidget {
  const _Back({required this.question});

  final Question question;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final answer = question.correctOption;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Answer', style: theme.textTheme.labelLarge),
        const SizedBox(height: 4),
        Text(answer.text, style: theme.textTheme.titleLarge),
        for (final text in [answer.explanation, question.explanation])
          if (text != null) ...[
            const SizedBox(height: 12),
            Text(text, style: theme.textTheme.bodyLarge),
          ],
      ],
    );
  }
}
