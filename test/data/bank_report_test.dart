import 'package:certprep_pro/src/data/content/bank_report.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

void main() {
  test('summarises valid files', () {
    final draft = questionJson('demo-0003')..['draft'] = true;
    final report = checkBankFiles([
      bankFile(
        bankJson(
          topics: {
            'demo.t': [questionJson('demo-0001'), draft],
          },
        ),
      ),
    ]);
    expect(report.valid, isTrue);
    expect(report.lines, [
      'OK demo.json: Demo Course (demo), 1 topic, 2 questions, 1 draft',
    ]);
  });

  test('lists every problem of an invalid file', () {
    final report = checkBankFiles([
      (name: 'broken.json', content: '{"formatVersion": 2}'),
    ]);
    expect(report.valid, isFalse);
    expect(report.lines.first, 'INVALID broken.json:');
    expect(report.lines.skip(1), everyElement(startsWith('  - ')));
    expect(report.lines, hasLength(4)); // track, course, topics missing
  });

  test('reports conflicts between valid files', () {
    final report = checkBankFiles([
      bankFile(bankJson(), name: 'a.json'),
      bankFile(bankJson(), name: 'b.json'),
    ]);
    expect(report.valid, isFalse);
    expect(report.lines.last, startsWith('CONFLICT: Course "demo"'));
  });
}
