import 'dart:convert';
import 'dart:math';

const branches = ['CSE', 'ECE', 'EEE', 'MECH', 'PROD'];
const commonCount = 5;
const branchCount = 3;
const durationMs = 5 * 60 * 1000;
const maxStrikes = 3;

class Question {
  Question(this.text, this.options, this.order, this.answer);
  final String text;
  final List<String> options;

  /// Display order of the original option indexes.
  final List<int> order;
  final int answer;
}

/// Stable seed, so a register number always gets the same paper.
int seedFor(String registerNo) => registerNo
    .trim()
    .toUpperCase()
    .codeUnits
    .fold(7, (h, c) => (h * 31 + c) & 0x3fffffff);

List<Question> buildPaper(String json, String branch, String registerNo) {
  final all = (jsonDecode(json) as List).cast<Map<String, dynamic>>();
  final random = Random(seedFor(registerNo));
  List<Map<String, dynamic>> pick(String b, int n) =>
      (all.where((q) => q['branch'] == b).toList()..shuffle(random))
          .take(n)
          .toList();
  return [...pick('COMMON', commonCount), ...pick(branch, branchCount)]
      .map((q) => Question(
            q['question'] as String,
            (q['options'] as List).cast<String>(),
            [0, 1, 2, 3]..shuffle(random),
            q['answer'] as int,
          ))
      .toList();
}

int score(List<Question> paper, Map<int, int> answers) => [
      for (var i = 0; i < paper.length; i++)
        if (answers[i] == paper[i].answer) i
    ].length;
