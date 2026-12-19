import 'dart:convert';

import '../../domain/banks.dart';
import '../../domain/catalog.dart';

/// The bank file format this parser reads. See docs/bank-format.md.
const int supportedBankFormatVersion = 2;

/// A question bank file, parsed and validated.
final class ParsedBank {
  ParsedBank({
    required this.track,
    required this.course,
    required List<Topic> topics,
    required List<Question> questions,
  }) : topics = List.unmodifiable(topics),
       questions = List.unmodifiable(questions);

  final Track track;
  final Course course;

  /// In authored order.
  final List<Topic> topics;

  /// In authored order, across all topics.
  final List<Question> questions;
}

/// Lowercase ASCII words joined by "-" or ".", e.g. `isc2-cc.network-security`.
final RegExp _idPattern = RegExp(r'^[a-z0-9]+(?:[-.][a-z0-9]+)*$');
final RegExp _optionIdPattern = RegExp(r'^[a-z0-9]+$');

const int _minOptions = 2;
const int _maxOptions = 8;

/// Parses and validates a JSON bank. Throws [BankFormatException] listing all
/// problems if the content is not a valid bank.
ParsedBank parseJsonBank(String content, {required String source}) {
  final Object? json;
  try {
    json = jsonDecode(content);
  } on FormatException catch (e) {
    throw BankFormatException(source, ['not valid JSON: ${e.message}']);
  }
  return parseBankData(json, source: source);
}

/// Validates decoded bank data (the JSON structure, however it was produced)
/// and turns it into a [ParsedBank].
///
/// Besides the shape of the data, it enforces:
/// - topic ids start with `<course id>.` and question ids with `<course id>-`,
///   so ids from different courses can never collide;
/// - ids are unique within their scope;
/// - each question has 2–8 options and exactly one correct option;
/// - unknown keys are errors, so a typo cannot silently drop data.
ParsedBank parseBankData(Object? json, {required String source}) {
  final parser = _BankParser();
  final bank = parser.parse(json);
  if (parser.issues.isNotEmpty || bank == null) {
    throw BankFormatException(source, parser.issues);
  }
  return bank;
}

/// Checks that banks loaded together are consistent: each course appears in
/// one file only, and each track id has one title. Throws
/// [BankConflictException] otherwise.
void checkBankSet(Iterable<({String name, ParsedBank bank})> banks) {
  final courseFiles = <String, String>{};
  final trackTitles = <String, ({String title, String file})>{};
  for (final (:name, :bank) in banks) {
    final previous = courseFiles[bank.course.id];
    if (previous != null) {
      throw BankConflictException(
        'Course "${bank.course.id}" is defined in both "$previous" and "$name".',
      );
    }
    courseFiles[bank.course.id] = name;
    final track = trackTitles.putIfAbsent(
      bank.track.id,
      () => (title: bank.track.title, file: name),
    );
    if (track.title != bank.track.title) {
      throw BankConflictException(
        'Track "${bank.track.id}" is called "${track.title}" in "${track.file}" '
        'but "${bank.track.title}" in "$name".',
      );
    }
  }
}

final class _BankParser {
  final List<String> issues = [];

  ParsedBank? parse(Object? json) {
    final root = _object(
      json,
      r'$',
      required: const {'formatVersion', 'track', 'course', 'topics'},
    );
    if (root == null) return null;

    final version = root['formatVersion'];
    if (version != supportedBankFormatVersion) {
      issues.add(
        r'$.formatVersion: expected '
        '$supportedBankFormatVersion, found ${jsonEncode(version)}',
      );
      return null;
    }

    final trackJson = _object(
      root['track'],
      r'$.track',
      required: const {'id', 'title'},
    );
    final courseJson = _object(
      root['course'],
      r'$.course',
      required: const {'id', 'title'},
    );
    final trackId = _id(trackJson?['id'], r'$.track.id');
    final trackTitle = _text(trackJson?['title'], r'$.track.title');
    final courseId = _id(courseJson?['id'], r'$.course.id');
    final courseTitle = _text(courseJson?['title'], r'$.course.title');

    final topicsJson = _list(root['topics'], r'$.topics');
    if (trackId == null ||
        trackTitle == null ||
        courseId == null ||
        courseTitle == null ||
        topicsJson == null) {
      return null;
    }

    final topics = <Topic>[];
    final questions = <Question>[];
    final topicIds = <String>{};
    final questionIds = <String>{};

    for (var t = 0; t < topicsJson.length; t++) {
      final path = '\$.topics[$t]';
      final topicJson = _object(
        topicsJson[t],
        path,
        required: const {'id', 'title', 'questions'},
      );
      if (topicJson == null) continue;
      final topicId = _id(topicJson['id'], '$path.id');
      final topicTitle = _text(topicJson['title'], '$path.title');
      if (topicId != null) {
        if (!topicId.startsWith('$courseId.')) {
          issues.add('$path.id: "$topicId" must start with "$courseId."');
        }
        if (!topicIds.add(topicId)) {
          issues.add('$path.id: duplicate topic id "$topicId"');
        }
      }
      final questionsJson = _list(topicJson['questions'], '$path.questions');
      if (topicId == null || topicTitle == null || questionsJson == null) {
        continue;
      }
      topics.add(Topic(id: topicId, courseId: courseId, title: topicTitle));

      for (var q = 0; q < questionsJson.length; q++) {
        final question = _question(
          questionsJson[q],
          '$path.questions[$q]',
          topicId: topicId,
          courseId: courseId,
          seenIds: questionIds,
        );
        if (question != null) questions.add(question);
      }
    }

    return ParsedBank(
      track: Track(id: trackId, title: trackTitle),
      course: Course(id: courseId, trackId: trackId, title: courseTitle),
      topics: topics,
      questions: questions,
    );
  }

  Question? _question(
    Object? json,
    String path, {
    required String topicId,
    required String courseId,
    required Set<String> seenIds,
  }) {
    final map = _object(
      json,
      path,
      required: const {'id', 'stem', 'options'},
      optional: const {'explanation', 'draft'},
    );
    if (map == null) return null;

    final id = _id(map['id'], '$path.id');
    if (id != null) {
      if (!id.startsWith('$courseId-')) {
        issues.add('$path.id: "$id" must start with "$courseId-"');
      }
      if (!seenIds.add(id)) issues.add('$path.id: duplicate question id "$id"');
    }
    final stem = _text(map['stem'], '$path.stem');
    final explanation = map.containsKey('explanation')
        ? _text(map['explanation'], '$path.explanation')
        : null;
    final draft = map['draft'] ?? false;
    if (draft is! bool) {
      issues.add(
        '$path.draft: expected true or false, found ${jsonEncode(draft)}',
      );
    }

    final optionsJson = _list(map['options'], '$path.options');
    final options = <AnswerOption>[];
    if (optionsJson != null) {
      if (optionsJson.length < _minOptions ||
          optionsJson.length > _maxOptions) {
        issues.add(
          '$path.options: expected $_minOptions–$_maxOptions options, '
          'found ${optionsJson.length}',
        );
      }
      final optionIds = <String>{};
      for (var o = 0; o < optionsJson.length; o++) {
        final option = _option(optionsJson[o], '$path.options[$o]', optionIds);
        if (option != null) options.add(option);
      }
      if (options.length == optionsJson.length) {
        final correct = options.where((o) => o.isCorrect).length;
        if (correct != 1) {
          issues.add(
            '$path.options: expected exactly 1 correct option, found $correct',
          );
        }
      }
    }

    if (id == null || stem == null || optionsJson == null) return null;
    return Question(
      id: id,
      topicId: topicId,
      stem: stem,
      explanation: explanation,
      options: options,
      isDraft: draft == true,
    );
  }

  AnswerOption? _option(Object? json, String path, Set<String> seenIds) {
    final map = _object(
      json,
      path,
      required: const {'id', 'text', 'correct'},
      optional: const {'explanation'},
    );
    if (map == null) return null;

    final rawId = map['id'];
    String? id;
    if (rawId is String && _optionIdPattern.hasMatch(rawId)) {
      id = rawId;
      if (!seenIds.add(id)) issues.add('$path.id: duplicate option id "$id"');
    } else {
      issues.add(
        '$path.id: expected lowercase letters or digits, '
        'found ${jsonEncode(rawId)}',
      );
    }
    final text = _text(map['text'], '$path.text');
    final correct = map['correct'];
    if (correct is! bool) {
      issues.add(
        '$path.correct: expected true or false, '
        'found ${jsonEncode(correct)}',
      );
    }
    final explanation = map.containsKey('explanation')
        ? _text(map['explanation'], '$path.explanation')
        : null;

    if (id == null || text == null || correct is! bool) return null;
    return AnswerOption(
      id: id,
      text: text,
      isCorrect: correct,
      explanation: explanation,
    );
  }

  Map<String, Object?>? _object(
    Object? json,
    String path, {
    required Set<String> required,
    Set<String> optional = const {},
  }) {
    if (json is! Map<String, Object?>) {
      issues.add('$path: expected an object');
      return null;
    }
    var ok = true;
    for (final key in required) {
      if (!json.containsKey(key)) {
        issues.add('$path: missing "$key"');
        ok = false;
      }
    }
    for (final key in json.keys) {
      if (!required.contains(key) && !optional.contains(key)) {
        // Reported, but the known keys are still validated.
        issues.add('$path: unknown key "$key"');
      }
    }
    return ok ? json : null;
  }

  List<Object?>? _list(Object? json, String path) {
    if (json is! List<Object?>) {
      issues.add('$path: expected a list');
      return null;
    }
    if (json.isEmpty) {
      issues.add('$path: must not be empty');
      return null;
    }
    return json;
  }

  String? _text(Object? json, String path) {
    if (json is! String || json.trim().isEmpty) {
      issues.add('$path: expected non-empty text');
      return null;
    }
    return json;
  }

  String? _id(Object? json, String path) {
    if (json is! String || !_idPattern.hasMatch(json)) {
      issues.add(
        '$path: expected an id of lowercase letters, digits, "-" or ".", '
        'found ${jsonEncode(json)}',
      );
      return null;
    }
    return json;
  }
}
