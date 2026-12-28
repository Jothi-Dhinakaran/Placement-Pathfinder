import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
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

  test('score counts correct answers only', () {
    final paper = buildPaper(json, 'ECE', 'x');
    expect(score(paper, {0: paper[0].answer, 1: (paper[1].answer + 1) % 4}), 1);
  });
}
