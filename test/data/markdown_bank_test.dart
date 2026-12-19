import 'package:certprep_pro/src/data/content/bank_files.dart';
import 'package:certprep_pro/src/data/content/markdown_bank.dart';
import 'package:certprep_pro/src/domain/banks.dart';
import 'package:flutter_test/flutter_test.dart';

const frontMatter = '''
---
formatVersion: 2
track: certifications
trackTitle: Certifications
course: demo
courseTitle: Demo Course
---
''';

const validBank = '''$frontMatter
# Demo Course

## Basics {#demo.basics}

### demo-0001
Which statement is true?
It continues on a second line.

Second paragraph of the stem.

- [ ] First option
  Why the first is wrong.
- [x] Second option
  Why the second is right,
  over two lines.
- [ ] Third option
- [ ] Fourth option

Explanation: General explanation
spanning lines.

And a second paragraph.

### demo-0002 [draft]
Short question?

- [X] Yes
- [ ] No

## Advanced {#demo.advanced}

### demo-0003
Another?
- [ ] A
- [x] B
''';

List<String> issuesOf(String markdown) {
  try {
    parseMarkdownBank(markdown, source: 'test.md');
  } on BankFormatException catch (e) {
    return e.issues;
  }
  fail('expected a BankFormatException');
}

void main() {
  test('parses a complete bank', () {
    final bank = parseMarkdownBank(validBank, source: 'demo.md');

    expect(bank.track.id, 'certifications');
    expect(bank.track.title, 'Certifications');
    expect(bank.course.id, 'demo');
    expect(bank.course.title, 'Demo Course');
    expect(bank.topics.map((t) => (t.id, t.title)), [
      ('demo.basics', 'Basics'),
      ('demo.advanced', 'Advanced'),
    ]);
    expect(bank.questions.map((q) => q.id), [
      'demo-0001',
      'demo-0002',
      'demo-0003',
    ]);

    final q1 = bank.questions.first;
    expect(
      q1.stem,
      'Which statement is true? It continues on a second line.\n\n'
      'Second paragraph of the stem.',
    );
    expect(q1.options.map((o) => o.id), ['a', 'b', 'c', 'd']);
    expect(q1.correctOption.id, 'b');
    expect(q1.options[0].explanation, 'Why the first is wrong.');
    expect(
      q1.options[1].explanation,
      'Why the second is right, over two lines.',
    );
    expect(q1.options[2].explanation, isNull);
    expect(
      q1.explanation,
      'General explanation spanning lines.\n\nAnd a second paragraph.',
    );
    expect(q1.isDraft, isFalse);

    final q2 = bank.questions[1];
    expect(q2.isDraft, isTrue);
    expect(q2.correctOption.text, 'Yes');
    expect(q2.explanation, isNull);
    expect(bank.questions[2].topicId, 'demo.advanced');
  });

  test('accepts Windows line endings and a byte order mark', () {
    final bank = parseMarkdownBank(
      '\uFEFF${validBank.replaceAll('\n', '\r\n')}',
      source: 'demo.md',
    );
    expect(bank.questions, hasLength(3));
  });

  test('requires the front matter', () {
    expect(
      issuesOf('## Basics {#demo.basics}\n'),
      contains('line 1: the file must start with a "---" front matter block'),
    );
    expect(
      issuesOf('---\nformatVersion: 2\ncourse: demo\n---\n'),
      containsAll([
        'line 1: front matter is missing "track"',
        'line 1: front matter is missing "trackTitle"',
        'line 1: front matter is missing "courseTitle"',
      ]),
    );
    expect(
      issuesOf('---\nformatVersion: 2\n'),
      contains('line 1: the front matter block is not closed with "---"'),
    );
  });

  test('reports unknown and duplicate front matter keys', () {
    final markdown = validBank.replaceFirst(
      'course: demo\n',
      'course: demo\ncourse: demo\nauthor: me\n',
    );
    expect(issuesOf(markdown), [
      'line 6: duplicate front matter key "course"',
      'line 7: unknown front matter key "author"',
    ]);
  });

  test('reports structural mistakes with line numbers', () {
    const markdown = '''$frontMatter
## Basics
### demo-0001
Stem?
- [x] A
- [ ] B
Loose text after the options
''';
    expect(issuesOf(markdown), [
      'line 9: a topic heading needs an id: "## Title {#course.topic-id}"',
      'line 10: expected a topic heading "## Title {#id}"',
      'line 11: expected a topic heading "## Title {#id}"',
      'line 12: expected a topic heading "## Title {#id}"',
      'line 13: expected a topic heading "## Title {#id}"',
      'line 14: expected a topic heading "## Title {#id}"',
    ]);

    const afterOptions = '''$frontMatter
## Basics {#demo.basics}
### demo-0001
Stem?
- [x] A
- [ ] B
Loose text after the options
''';
    expect(issuesOf(afterOptions), [
      'line 14: unexpected text after the options; start the general '
          'explanation with "Explanation:" or indent an option explanation '
          'by two spaces',
    ]);
  });

  test('points validation errors at the right line', () {
    const markdown = '''$frontMatter
## Basics {#demo.basics}

### demo-0001
Two right answers?
- [x] A
- [x] B

### other-0002
- [x] A
- [ ] B
''';
    expect(issuesOf(markdown), [
      'line 11: options: expected exactly 1 correct option, found 2',
      // A question missing a required part is not checked further.
      'line 16: missing "stem"',
    ]);

    const wrongPrefix = '''$frontMatter
## Basics {#demo.basics}

### other-0002
Stem?
- [x] A
- [ ] B
''';
    expect(issuesOf(wrongPrefix), [
      'line 11: id: "other-0002" must start with "demo-"',
    ]);
  });

  test('a file type outside JSON and Markdown is rejected', () {
    expect(
      () => parseBankFile((name: 'bank.txt', content: '')),
      throwsA(
        isA<BankFormatException>().having(
          (e) => e.issues.single,
          'issue',
          'unsupported file type: use a .json or .md file',
        ),
      ),
    );
  });

  test('parseBankFile picks the parser by extension, in any case', () {
    expect(
      parseBankFile((name: 'Demo.MD', content: validBank)).questions,
      hasLength(3),
    );
  });
}
