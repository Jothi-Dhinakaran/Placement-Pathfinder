import 'dart:convert';

import 'package:flutter/services.dart';

import 'quiz.dart';
import 'results.dart';

const _channel = MethodChannel('pathfinder/guard');

/// An unfinished attempt. It keeps the whole paper, so later changes to the
/// questions on the phone do not affect it.
class Progress {
  Progress({
    required this.name,
    required this.regNo,
    required this.branch,
    required this.paper,
    required this.minutes,
    required this.answers,
    required this.index,
    required this.remaining,
    required this.strikes,
    required this.resumes,
  });

  Progress.fromJson(Map<String, dynamic> m)
      : name = m['name'] as String,
        regNo = m['regNo'] as String,
        branch = m['branch'] as String,
        paper = [
          for (final q in m['paper'] as List)
            Question(
                q['text'] as String,
                (q['options'] as List).cast<String>(),
                (q['order'] as List).cast<int>(),
                q['answer'] as int)
        ],
        minutes = m['minutes'] as int,
        answers = {
          for (final e in (m['answers'] as Map<String, dynamic>).entries)
            int.parse(e.key): e.value as int
        },
        index = m['index'] as int,
        remaining = m['remaining'] as int,
        strikes = m['strikes'] as int,
        resumes = m['resumes'] as int;

  final String name, regNo, branch;
  final List<Question> paper;
  final Map<int, int> answers;

  /// [remaining] is in milliseconds. [resumes] counts invigilator resumes.
  final int minutes, index, remaining, strikes, resumes;

  Map<String, dynamic> toJson() => {
        'name': name,
        'regNo': regNo,
        'branch': branch,
        'paper': [
          for (final q in paper)
            {
              'text': q.text,
              'options': q.options,
              'order': q.order,
              'answer': q.answer,
            }
        ],
        'minutes': minutes,
        'answers': {for (final e in answers.entries) '${e.key}': e.value},
        'index': index,
        'remaining': remaining,
        'strikes': strikes,
        'resumes': resumes,
      };

  Result toResult(String reason) => Result(
        attemptId: '$regNo-'
            '${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}',
        name: name,
        regNo: regNo,
        branch: branch,
        marks: score(paper, answers),
        total: paper.length,
        strikes: strikes,
        reason: resumes == 0 ? reason : '$reason (resumed $resumes)',
        seconds: ((minutes * 60 * 1000 - remaining) / 1000).round(),
        // Original option letter per question, in the order shown.
        answers: [
          for (var i = 0; i < paper.length; i++)
            answers[i] == null ? '-' : 'ABCD'[answers[i]!]
        ].join(),
      );
}

/// Saving a result removes the progress, so only one of them exists.
Future<void> saveProgress(Progress p) =>
    _channel.invokeMethod('saveProgress', jsonEncode(p.toJson()));

Future<Progress?> loadProgress() async {
  final saved = await _channel.invokeMethod<String>('loadProgress');
  return saved == null
      ? null
      : Progress.fromJson(jsonDecode(saved) as Map<String, dynamic>);
}
