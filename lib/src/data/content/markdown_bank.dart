import '../../domain/banks.dart';
import 'bank_parser.dart';

/// Parses a Markdown question bank (see docs/bank-format.md).
///
/// The Markdown is converted to the same structure as a JSON bank and checked
/// by the same validator, so both formats follow identical rules. Problems are
/// reported with line numbers.
ParsedBank parseMarkdownBank(String content, {required String source}) {
  final reader = _MarkdownBankReader(content);
  final data = reader.read();
  if (reader.issues.isNotEmpty) {
    throw BankFormatException(source, reader.issues);
  }
  try {
    return parseBankData(data, source: source);
  } on BankFormatException catch (e) {
    throw BankFormatException(source, [
      for (final issue in e.issues) reader.locate(issue),
    ]);
  }
}

const _frontMatterKeys = {
  'formatVersion',
  'track',
  'trackTitle',
  'course',
  'courseTitle',
};

final _topicHeading = RegExp(r'^##\s+(.*?)\s*\{#([^}]*)\}\s*$');
final _questionHeading = RegExp(r'^###\s+(\S+)(?:\s+\[(draft)\])?\s*$');
final _option = RegExp(r'^- \[( |x|X)\] (.*)$');
final _explanation = RegExp(r'^Explanation:\s*(.*)$');
final _frontMatterLine = RegExp(r'^([A-Za-z]+):\s*(.*)$');

/// Converts Markdown lines into bank data, remembering the line of every
/// element so validation errors can point at it.
final class _MarkdownBankReader {
  _MarkdownBankReader(String content)
    : _lines = content
          .replaceFirst('\uFEFF', '')
          .replaceAll('\r\n', '\n')
          .replaceAll('\r', '\n')
          .split('\n');

  final List<String> _lines;
  final List<String> issues = [];

  /// Data path (as the validator reports it) → 1-based line number.
  final Map<String, int> _lineOf = {r'$': 1};

  Map<String, Object?> read() {
    final data = <String, Object?>{};
    var i = _readFrontMatter(data);
    final topics = <Map<String, Object?>>[];
    data['topics'] = topics;

    // Before the first topic: blank lines and at most one "# Title" line.
    var sawTitle = false;
    for (; i < _lines.length; i++) {
      final line = _lines[i];
      if (line.trim().isEmpty) continue;
      if (line.startsWith('## ')) break;
      if (line.startsWith('# ') && !sawTitle) {
        sawTitle = true;
        continue;
      }
      _issue(i, 'unexpected text before the first topic ("## Title {#id}")');
    }

    while (i < _lines.length) {
      final line = _lines[i];
      if (line.trim().isEmpty) {
        i++;
        continue;
      }
      final topic = _topicHeading.firstMatch(line);
      if (topic == null) {
        _issue(
          i,
          line.startsWith('##') && !line.startsWith('###')
              ? 'a topic heading needs an id: "## Title {#course.topic-id}"'
              : 'expected a topic heading "## Title {#id}"',
        );
        i++;
        continue;
      }
      final path = '\$.topics[${topics.length}]';
      _lineOf[path] = i + 1;
      final questions = <Map<String, Object?>>[];
      topics.add({
        'id': topic.group(2)!.trim(),
        'title': topic.group(1)!,
        'questions': questions,
      });
      i = _readQuestions(i + 1, path, questions);
    }
    return data;
  }

  /// Reads the `---` block at the top. Returns the index after it.
  int _readFrontMatter(Map<String, Object?> data) {
    if (_lines.isEmpty || _lines.first.trim() != '---') {
      _issue(0, 'the file must start with a "---" front matter block');
      return 0;
    }
    final values = <String, ({String value, int line})>{};
    var i = 1;
    for (; i < _lines.length; i++) {
      final line = _lines[i];
      if (line.trim() == '---') break;
      if (line.trim().isEmpty) continue;
      final match = _frontMatterLine.firstMatch(line);
      if (match == null) {
        _issue(i, 'expected "key: value" in the front matter');
        continue;
      }
      final key = match.group(1)!;
      if (!_frontMatterKeys.contains(key)) {
        _issue(i, 'unknown front matter key "$key"');
      } else if (values.containsKey(key)) {
        _issue(i, 'duplicate front matter key "$key"');
      } else {
        values[key] = (value: match.group(2)!.trim(), line: i + 1);
      }
    }
    if (i == _lines.length) {
      _issue(0, 'the front matter block is not closed with "---"');
      return i;
    }
    for (final key in _frontMatterKeys) {
      if (!values.containsKey(key)) _issue(0, 'front matter is missing "$key"');
    }

    final version = values['formatVersion'];
    if (version != null) {
      data['formatVersion'] = int.tryParse(version.value) ?? version.value;
      _lineOf[r'$.formatVersion'] = version.line;
    }
    for (final (key, idKey, titleKey) in const [
      ('track', 'track', 'trackTitle'),
      ('course', 'course', 'courseTitle'),
    ]) {
      final id = values[idKey];
      final title = values[titleKey];
      data[key] = {'id': ?id?.value, 'title': ?title?.value};
      if (id != null) _lineOf['\$.$key.id'] = id.line;
      if (title != null) _lineOf['\$.$key.title'] = title.line;
      _lineOf['\$.$key'] = (id ?? title)?.line ?? 1;
    }
    return i + 1;
  }

  /// Reads questions until the next topic heading. Returns its index.
  int _readQuestions(
    int start,
    String topicPath,
    List<Map<String, Object?>> questions,
  ) {
    var i = start;
    while (i < _lines.length) {
      final line = _lines[i];
      if (line.startsWith('## ')) return i;
      if (line.trim().isEmpty) {
        i++;
        continue;
      }
      final heading = _questionHeading.firstMatch(line);
      if (heading == null) {
        _issue(i, 'expected a question heading "### question-id"');
        i++;
        continue;
      }
      final path = '$topicPath.questions[${questions.length}]';
      _lineOf[path] = i + 1;
      final question = <String, Object?>{'id': heading.group(1)!};
      if (heading.group(2) != null) question['draft'] = true;
      questions.add(question);
      i = _readQuestionBody(i + 1, path, question);
    }
    return i;
  }

  /// Reads a question's stem, options and explanation. Returns the index of
  /// the next heading (or the end).
  int _readQuestionBody(int start, String path, Map<String, Object?> question) {
    var i = start;
    bool isHeading(String line) =>
        line.startsWith('## ') || line.startsWith('### ');

    // Stem: everything up to the first option.
    final stem = <String>[];
    for (; i < _lines.length; i++) {
      final line = _lines[i];
      if (isHeading(line) || _option.hasMatch(line)) break;
      if (_explanation.hasMatch(line)) {
        _issue(i, '"Explanation:" must come after the options');
      }
      stem.add(line);
    }
    final stemText = _paragraphs(stem);
    if (stemText.isNotEmpty) question['stem'] = stemText;
    _lineOf['$path.stem'] = start + 1;

    // Options, each optionally followed by indented explanation lines.
    final options = <Map<String, Object?>>[];
    question['options'] = options;
    while (i < _lines.length) {
      final match = _option.firstMatch(_lines[i]);
      if (match == null) break;
      final optionPath = '$path.options[${options.length}]';
      _lineOf[optionPath] = i + 1;
      final option = <String, Object?>{
        'id': _optionId(options.length),
        'text': match.group(2)!,
        'correct': match.group(1) != ' ',
      };
      options.add(option);
      i++;
      final explanation = <String>[];
      while (i < _lines.length &&
          _lines[i].trim().isNotEmpty &&
          (_lines[i].startsWith('  ') || _lines[i].startsWith('\t'))) {
        explanation.add(_lines[i]);
        i++;
      }
      if (explanation.isNotEmpty) {
        option['explanation'] = _paragraphs(explanation);
      }
      while (i < _lines.length && _lines[i].trim().isEmpty) {
        i++;
      }
    }

    // Optional general explanation, up to the next heading.
    if (i < _lines.length && !isHeading(_lines[i])) {
      final match = _explanation.firstMatch(_lines[i]);
      if (match == null) {
        _issue(
          i,
          'unexpected text after the options; start the general explanation '
          'with "Explanation:" or indent an option explanation by two spaces',
        );
        while (i < _lines.length && !isHeading(_lines[i])) {
          i++;
        }
        return i;
      }
      _lineOf['$path.explanation'] = i + 1;
      final text = [match.group(1)!];
      i++;
      for (; i < _lines.length && !isHeading(_lines[i]); i++) {
        if (_option.hasMatch(_lines[i])) {
          _issue(i, 'options must come before "Explanation:"');
        }
        text.add(_lines[i]);
      }
      final explanation = _paragraphs(text);
      if (explanation.isEmpty) {
        _issue(_lineOf['$path.explanation']! - 1, 'the explanation is empty');
      } else {
        question['explanation'] = explanation;
      }
    }
    return i;
  }

  /// Joins lines into text: lines of one paragraph are joined with a space,
  /// paragraphs are separated by a blank line.
  String _paragraphs(List<String> lines) {
    final paragraphs = <String>[];
    final current = <String>[];
    void flush() {
      if (current.isNotEmpty) paragraphs.add(current.join(' '));
      current.clear();
    }

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        flush();
      } else {
        current.add(trimmed);
      }
    }
    flush();
    return paragraphs.join('\n\n');
  }

  /// Option ids follow the order of the options: a, b, c, …
  String _optionId(int index) =>
      index < 26 ? String.fromCharCode(0x61 + index) : 'o$index';

  void _issue(int index, String message) =>
      issues.add('line ${index + 1}: $message');

  /// Rewrites a validator issue (`path: message`) to point at a line.
  String locate(String issue) {
    final separator = issue.indexOf(': ');
    if (separator < 0) return issue;
    final path = issue.substring(0, separator);
    final message = issue.substring(separator + 2);
    var best = r'$';
    for (final known in _lineOf.keys) {
      if (known.length > best.length &&
          (path == known ||
              path.startsWith('$known.') ||
              path.startsWith('$known['))) {
        best = known;
      }
    }
    final rest = path.substring(best.length).replaceFirst(RegExp(r'^\.'), '');
    return 'line ${_lineOf[best]}: ${rest.isEmpty ? '' : '$rest: '}$message';
  }
}
