import 'dart:convert';

import 'package:certprep_pro/src/domain/banks.dart';
import 'package:certprep_pro/src/data/content/bank_parser.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

ParsedBank parse(Object json) =>
    parseJsonBank(jsonEncode(json), source: 'test');

/// The issues reported for [json].
List<String> issuesOf(Object json) {
  try {
    parse(json);
  } on BankFormatException catch (e) {
    return e.issues;
  }
  fail('expected a BankFormatException');
}

void main() {
  test('parses a valid bank in authored order', () {
    final bank = parse(bankJson());

    expect(bank.track.id, 'certifications');
    expect(bank.course.id, 'demo');
    expect(bank.course.trackId, 'certifications');
    expect(bank.topics.map((t) => t.id), ['demo.basics', 'demo.advanced']);
    expect(bank.questions.map((q) => q.id), [
      'demo-0001',
      'demo-0002',
      'demo-0003',
    ]);
    final q2 = bank.questions[1];
    expect(q2.topicId, 'demo.basics');
    expect(q2.options.map((o) => o.id), ['a', 'b', 'c', 'd']);
    expect(q2.correctOption.id, 'c');
    expect(q2.explanation, 'Because.');
  });

  test('keeps text exactly as written', () {
    final bank = parse(
      bankJson(
        topics: {
          'demo.t': [questionJson('demo-0001', stem: '  Spaced  stem?  ')],
        },
      ),
    );
    expect(bank.questions.single.stem, '  Spaced  stem?  ');
  });

  test('accepts optional explanations on questions and options', () {
    final question0 = questionJson('demo-0001', explanation: null);
    final firstOption =
        (question0['options']! as List<Map<String, Object?>>).first;
    firstOption['explanation'] = 'Why a is right.';
    final json = bankJson(
      topics: {
        'demo.t': [question0],
      },
    );

    final question = parse(json).questions.single;
    expect(question.explanation, isNull);
    expect(question.options.first.explanation, 'Why a is right.');
    expect(question.options[1].explanation, isNull);
  });

  test('reads the optional draft flag', () {
    final draft = questionJson('demo-0001')..['draft'] = true;
    final bank = parse(
      bankJson(
        topics: {
          'demo.t': [draft, questionJson('demo-0002')],
        },
      ),
    );
    expect(bank.questions.map((q) => q.isDraft), [true, false]);

    final wrong = questionJson('demo-0001')..['draft'] = 'yes';
    expect(
      issuesOf(
        bankJson(
          topics: {
            'demo.t': [wrong],
          },
        ),
      ),
      [r'$.topics[0].questions[0].draft: expected true or false, found "yes"'],
    );
  });

  test('rejects text that is not JSON', () {
    expect(
      () => parseJsonBank('{not json', source: 'broken.json'),
      throwsA(
        isA<BankFormatException>()
            .having((e) => e.source, 'source', 'broken.json')
            .having(
              (e) => e.issues.single,
              'issue',
              contains('not valid JSON'),
            ),
      ),
    );
  });

  test('rejects other format versions', () {
    final json = bankJson()..['formatVersion'] = 1;
    expect(issuesOf(json).single, contains('formatVersion: expected 2'));
  });

  test('reports a misspelt key instead of ignoring it', () {
    final json = bankJson();
    final topic = (json['topics']! as List).first as Map<String, Object?>;
    final q = (topic['questions']! as List).first as Map<String, Object?>;
    q['explenation'] = q.remove('explanation');

    expect(issuesOf(json), [
      r'$.topics[0].questions[0]: unknown key "explenation"',
    ]);
  });

  test('requires exactly one correct option', () {
    final none = questionJson('demo-0001')
      ..['options'] = [
        {'id': 'a', 'text': 'A', 'correct': false},
        {'id': 'b', 'text': 'B', 'correct': false},
      ];
    final two = questionJson('demo-0002')
      ..['options'] = [
        {'id': 'a', 'text': 'A', 'correct': true},
        {'id': 'b', 'text': 'B', 'correct': true},
      ];
    final issues = issuesOf(
      bankJson(
        topics: {
          'demo.t': [none, two],
        },
      ),
    );
    expect(issues, [
      r'$.topics[0].questions[0].options: expected exactly 1 correct option, found 0',
      r'$.topics[0].questions[1].options: expected exactly 1 correct option, found 2',
    ]);
  });

  test('limits the number of options', () {
    final one = questionJson('demo-0001')
      ..['options'] = [
        {'id': 'a', 'text': 'A', 'correct': true},
      ];
    expect(
      issuesOf(
        bankJson(
          topics: {
            'demo.t': [one],
          },
        ),
      ).single,
      contains('expected 2–8 options, found 1'),
    );
  });

  test('requires ids to be unique and inside the course namespace', () {
    final dupOption = questionJson('demo-0002')
      ..['options'] = [
        {'id': 'a', 'text': 'A', 'correct': true},
        {'id': 'a', 'text': 'B', 'correct': false},
      ];
    final issues = issuesOf(
      bankJson(
        topics: {
          'demo.t': [questionJson('demo-0001'), dupOption],
          'other.t': [questionJson('demo-0001'), questionJson('other-0009')],
        },
      ),
    );
    expect(issues, [
      r'$.topics[0].questions[1].options[1].id: duplicate option id "a"',
      r'$.topics[1].id: "other.t" must start with "demo."',
      r'$.topics[1].questions[0].id: duplicate question id "demo-0001"',
      r'$.topics[1].questions[1].id: "other-0009" must start with "demo-"',
    ]);
  });

  test('rejects malformed ids, empty text and wrong types', () {
    final bad = <String, Object?>{
      'id': 'Demo 1',
      'stem': '   ',
      'options': [
        {'id': 'A', 'text': 'A', 'correct': 'yes'},
        {'id': 'b', 'text': 'B', 'correct': false},
      ],
    };
    final issues = issuesOf(
      bankJson(
        topics: {
          'demo.t': [bad],
        },
      ),
    );
    expect(issues, [
      r'$.topics[0].questions[0].id: expected an id of lowercase letters, digits, "-" or ".", found "Demo 1"',
      r'$.topics[0].questions[0].stem: expected non-empty text',
      r'$.topics[0].questions[0].options[0].id: expected lowercase letters or digits, found "A"',
      r'$.topics[0].questions[0].options[0].correct: expected true or false, found "yes"',
    ]);
  });

  test('rejects empty topic and question lists', () {
    expect(issuesOf(bankJson()..['topics'] = <Object>[]), [
      r'$.topics: must not be empty',
    ]);
    expect(issuesOf(bankJson(topics: {'demo.t': []})), [
      r'$.topics[0].questions: must not be empty',
    ]);
  });
}
