import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../domain/catalog.dart';

final tracksWithCoursesProvider =
    FutureProvider.autoDispose<List<TrackWithCourses>>(
      (ref) => ref.watch(catalogRepositoryProvider).tracksWithCourses(),
    );

final courseProvider = FutureProvider.autoDispose.family<Course?, String>(
  (ref, courseId) => ref.watch(catalogRepositoryProvider).course(courseId),
);

final topicsWithCountsProvider = FutureProvider.autoDispose
    .family<List<TopicWithCount>, String>(
      (ref, courseId) =>
          ref.watch(catalogRepositoryProvider).topicsWithCounts(courseId),
    );

final topicProvider = FutureProvider.autoDispose.family<Topic?, String>(
  (ref, topicId) => ref.watch(catalogRepositoryProvider).topic(topicId),
);

/// The title of a scope: the topic's if there is one, else the course's.
final scopeTitleProvider = FutureProvider.autoDispose
    .family<String?, StudyScope>((ref, scope) async {
      final topicId = scope.topicId;
      if (topicId != null) {
        return (await ref.watch(topicProvider(topicId).future))?.title;
      }
      return (await ref.watch(courseProvider(scope.courseId).future))?.title;
    });
