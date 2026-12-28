import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:placement_pathfinder/bank.dart';
import 'package:placement_pathfinder/quiz.dart';

void main() {
  final json = File('assets/questions.json').readAsStringSync();

  test('every branch gets a full paper', () {
    for (final b in branches) {
      expect(buildPaper(json, b, '21CS001').length, commonCount + branchCount);
    }
  });

  test('same register number gives the same paper', () {
    List<String> paper() =>
        buildPaper(json, 'MECH', '21me007').map((q) => q.text).toList();
    expect(paper(), paper());
  });

  test('the sample CSV imports', () {
    final bank = bankFromCsv(File('data/questions.csv').readAsStringSync());
    expect(buildPaper(bank, 'PROD', 'x').length, commonCount + branchCount);
  });

  test('quoted commas are kept, bad files are refused', () {
    expect(parseCsv('a,"b, ""c""",d').single, ['a', 'b, "c"', 'd']);
    expect(() => bankFromCsv('wrong,header'), throwsFormatException);
  });

  test('score counts correct answers only', () {
    final paper = buildPaper(json, 'ECE', 'x');
    expect(score(paper, {0: paper[0].answer, 1: (paper[1].answer + 1) % 4}), 1);
  });
}
