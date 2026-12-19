import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/catalog.dart';
import '../domain/progress.dart';
import '../features/banks/banks_screen.dart';
import '../features/bookmarks/bookmarks_screen.dart';
import '../features/flashcards/flashcards_screen.dart';
import '../features/home/home_screen.dart';
import '../features/practice/quiz_screen.dart';
import '../features/practice/summary_screen.dart';
import '../features/progress/progress_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/study/course_picker_screen.dart';
import '../features/study/topic_picker_screen.dart';

/// Locations used by the app, so screens never build paths by hand.
abstract final class Routes {
  static const home = '/';
  static const bookmarks = '/bookmarks';
  static const progress = '/progress';
  static const settings = '/settings';
  static const banks = '/settings/banks';

  static String courses(StudyPurpose purpose) => '/${purpose.name}';

  static String topics(StudyPurpose purpose, String courseId) =>
      '/${purpose.name}/$courseId';

  static String quiz(StudyScope scope, StudyMode mode) => Uri(
    path: '/practice/${scope.courseId}/quiz',
    queryParameters: {'mode': mode.name, 'topic': ?scope.topicId},
  ).toString();

  static String flashcards(StudyScope scope) => Uri(
    path: '/flashcards/${scope.courseId}/deck',
    queryParameters: {'topic': ?scope.topicId},
  ).toString();

  static String summary(int sessionId) => '/summary/$sessionId';
}

/// What the course and topic pickers lead to.
enum StudyPurpose { practice, flashcards }

/// Created once for the app's lifetime, as go_router requires.
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: Routes.home,
        builder: (context, state) => const HomeScreen(),
        routes: [
          for (final purpose in StudyPurpose.values)
            GoRoute(
              path: purpose.name,
              builder: (context, state) => CoursePickerScreen(purpose: purpose),
              routes: [
                GoRoute(
                  path: ':courseId',
                  builder: (context, state) => TopicPickerScreen(
                    purpose: purpose,
                    courseId: state.pathParameters['courseId']!,
                  ),
                  routes: [
                    if (purpose == StudyPurpose.practice)
                      GoRoute(
                        path: 'quiz',
                        builder: (context, state) {
                          final mode = StudyMode.values
                              .asNameMap()[state.uri.queryParameters['mode']];
                          if (mode == null) return const _NotFoundScreen();
                          return QuizScreen(
                            request: (scope: _scope(state), mode: mode),
                          );
                        },
                      )
                    else
                      GoRoute(
                        path: 'deck',
                        builder: (context, state) =>
                            FlashcardsScreen(scope: _scope(state)),
                      ),
                  ],
                ),
              ],
            ),
          GoRoute(
            path: 'summary/:sessionId',
            builder: (context, state) {
              final id = int.tryParse(state.pathParameters['sessionId']!);
              if (id == null) return const _NotFoundScreen();
              return SummaryScreen(sessionId: id);
            },
          ),
          GoRoute(
            path: 'bookmarks',
            builder: (context, state) => const BookmarksScreen(),
          ),
          GoRoute(
            path: 'progress',
            builder: (context, state) => const ProgressScreen(),
          ),
          GoRoute(
            path: 'settings',
            builder: (context, state) => const SettingsScreen(),
            routes: [
              GoRoute(
                path: 'banks',
                builder: (context, state) => const BanksScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => const _NotFoundScreen(),
  );
  ref.onDispose(router.dispose);
  return router;
});

StudyScope _scope(GoRouterState state) => (
  courseId: state.pathParameters['courseId']!,
  topicId: state.uri.queryParameters['topic'],
);

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('This page does not exist.'),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go(Routes.home),
                child: const Text('Go to home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
