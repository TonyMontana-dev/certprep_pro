import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../domain/catalog.dart';

final bookmarkedIdsProvider = StreamProvider.autoDispose<Set<String>>(
  (ref) => ref.watch(bookmarkRepositoryProvider).watchBookmarkedIds(),
);

final bookmarkedQuestionsProvider = StreamProvider.autoDispose<List<Question>>(
  (ref) => ref.watch(bookmarkRepositoryProvider).watchBookmarkedQuestions(),
);

Future<void> toggleBookmark(
  WidgetRef ref,
  String questionId, {
  required bool saved,
}) {
  final repo = ref.read(bookmarkRepositoryProvider);
  return saved
      ? repo.remove(questionId)
      : repo.add(questionId, at: ref.read(clockProvider)());
}
