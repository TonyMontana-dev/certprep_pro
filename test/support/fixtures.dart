import 'dart:convert';

import 'package:certprep_pro/src/data/content/bank_sync.dart';
import 'package:certprep_pro/src/data/db/app_database.dart';
import 'package:certprep_pro/src/domain/catalog.dart';
import 'package:drift/native.dart';

/// A fresh in-memory database. Close it in tearDown.
AppDatabase memoryDatabase() => AppDatabase(NativeDatabase.memory());

/// A question JSON object with options a–d, where [correct] is right.
Map<String, Object?> questionJson(
  String id, {
  String? stem,
  String correct = 'a',
  String? explanation = 'Because.',
}) => {
  'id': id,
  'stem': stem ?? 'Stem of $id?',
  'explanation': ?explanation,
  'options': [
    for (final o in ['a', 'b', 'c', 'd'])
      {'id': o, 'text': 'Option $o of $id', 'correct': o == correct},
  ],
};

/// A valid bank JSON object for course `demo`.
Map<String, Object?> bankJson({
  String courseId = 'demo',
  String courseTitle = 'Demo Course',
  String trackId = 'certifications',
  String trackTitle = 'Certifications',
  Map<String, List<Map<String, Object?>>>? topics,
}) => {
  'formatVersion': 2,
  'track': {'id': trackId, 'title': trackTitle},
  'course': {'id': courseId, 'title': courseTitle},
  'topics': [
    for (final MapEntry(key: topicId, value: questions)
        in (topics ??
                {
                  '$courseId.basics': [
                    questionJson('$courseId-0001'),
                    questionJson('$courseId-0002', correct: 'c'),
                  ],
                  '$courseId.advanced': [questionJson('$courseId-0003')],
                })
            .entries)
      {'id': topicId, 'title': 'Topic $topicId', 'questions': questions},
  ],
};

BankFile bankFile(Map<String, Object?> json, {String name = 'demo.json'}) =>
    (name: name, content: jsonEncode(json));

/// A question with options a–d where [correct] is right.
Question question(String id, {String correct = 'a', String topicId = 't'}) =>
    Question(
      id: id,
      topicId: topicId,
      stem: 'Stem $id',
      options: [
        for (final o in ['a', 'b', 'c', 'd'])
          AnswerOption(id: o, text: 'Option $o', isCorrect: o == correct),
      ],
    );
