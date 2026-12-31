import 'dart:convert';
import 'dart:math';

const branches = ['CSE', 'ECE', 'EEE', 'MECH', 'PROD'];
const commonCount = 5;
const branchCount = 3;
const quizMinutes = 5;
const maxStrikes = 3;

/// Paper size and time. The organiser can change these in the app.
class QuizSize {
  const QuizSize(
      {this.common = commonCount,
      this.branch = branchCount,
      this.minutes = quizMinutes});

  QuizSize.fromJson(Map<String, dynamic> m)
      : common = m['common'] as int,
        branch = m['branch'] as int,
        minutes = m['minutes'] as int;

  final int common, branch, minutes;

  Map<String, dynamic> toJson() =>
      {'common': common, 'branch': branch, 'minutes': minutes};

  /// Null when the size can be used.
  String? get problem {
    if (common < 0 || branch < 0 || common + branch < 1) {
      return 'The quiz needs at least 1 question';
    }
    if (common > 100 || branch > 100) return 'Use 100 questions or fewer';
    if (minutes < 1 || minutes > 180) return 'Time must be 1 to 180 minutes';
    return null;
  }
}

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

List<Question> buildPaper(String json, String branch, String registerNo,
    [QuizSize size = const QuizSize()]) {
  final all = (jsonDecode(json) as List).cast<Map<String, dynamic>>();
  final random = Random(seedFor(registerNo));
  List<Map<String, dynamic>> pick(String b, int n) =>
      (all.where((q) => q['branch'] == b).toList()..shuffle(random))
          .take(n)
          .toList();
  return [...pick('COMMON', size.common), ...pick(branch, size.branch)]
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
