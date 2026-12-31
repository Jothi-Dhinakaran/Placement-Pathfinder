import 'dart:convert';

import 'package:flutter/services.dart';

import 'quiz.dart';

const _channel = MethodChannel('pathfinder/guard');
const columns = 'id,branch,topic,question,option_a,option_b,option_c,option_d,answer';

/// Splits CSV text into rows, allowing quoted commas, quotes and line breaks.
List<List<String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  final s = text.replaceAll('\ufeff', '').replaceAll('\r\n', '\n');
  void endCell() {
    row.add(cell.toString().trim());
    cell.clear();
  }

  void endRow() {
    endCell();
    if (row.any((c) => c.isNotEmpty)) rows.add(row);
    row = [];
  }

  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (quoted) {
      if (c != '"') {
        cell.write(c);
      } else if (i + 1 < s.length && s[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      endCell();
    } else if (c == '\n') {
      endRow();
    } else {
      cell.write(c);
    }
  }
  endRow();
  return rows;
}

/// Turns a question CSV into the bank JSON, or throws the list of problems.
String bankFromCsv(String text) {
  final rows = parseCsv(text);
  if (rows.isEmpty || rows.first.join(',').toLowerCase() != columns) {
    throw const FormatException('First row must be: $columns');
  }
  final errors = <String>[];
  final ids = <String>{};
  final out = <Map<String, dynamic>>[];
  for (var i = 1; i < rows.length; i++) {
    final r = rows[i];
    final n = i + 1;
    if (r.length != 9) {
      errors.add('Row $n: needs 9 columns');
      continue;
    }
    final options = r.sublist(4, 8);
    final answer = ['A', 'B', 'C', 'D'].indexOf(r[8].toUpperCase());
    if (r[0].isEmpty || !ids.add(r[0])) errors.add('Row $n: id missing or repeated');
    if (r[1] != 'COMMON' && !branches.contains(r[1])) {
      errors.add('Row $n: unknown branch ${r[1]}');
    }
    if (r[3].isEmpty || options.contains('') || options.toSet().length != 4) {
      errors.add('Row $n: needs a question and 4 different options');
    }
    if (answer < 0) errors.add('Row $n: answer must be A, B, C or D');
    out.add({
      'id': r[0],
      'branch': r[1],
      'question': r[3],
      'options': options,
      'answer': answer,
    });
  }
  if (errors.isNotEmpty) throw FormatException(errors.take(8).join('\n'));
  return jsonEncode(out);
}

/// Groups with fewer questions than the quiz size asks for.
List<String> shortages(List<Map<String, dynamic>> bank, QuizSize size,
    {List<String> groups = const ['COMMON', ...branches]}) {
  final out = <String>[];
  for (final b in groups) {
    final need = b == 'COMMON' ? size.common : size.branch;
    final have = bank.where((q) => q['branch'] == b).length;
    if (have < need) out.add('$b has $have of $need questions');
  }
  return out;
}

/// First free id for a branch, such as CSE-004.
String nextId(List<Map<String, dynamic>> bank, String branch) {
  final used = {for (final q in bank) q['id']};
  var n = 1;
  String id() => '$branch-${n.toString().padLeft(3, '0')}';
  while (used.contains(id())) {
    n++;
  }
  return id();
}

/// Null when the question can be saved.
String? questionProblem(String question, List<String> options, int? answer) {
  if (question.isEmpty) return 'Enter the question';
  if (options.contains('')) return 'Fill in all 4 options';
  if (options.toSet().length != 4) return 'The 4 options must be different';
  if (answer == null) return 'Choose the correct answer';
  return null;
}

Future<List<Map<String, dynamic>>> loadQuestions() async =>
    (jsonDecode(await loadBank()) as List).cast<Map<String, dynamic>>();

Future<QuizSize> loadSize() async {
  final saved = await _channel.invokeMethod<String>('loadSize');
  return saved == null
      ? const QuizSize()
      : QuizSize.fromJson(jsonDecode(saved) as Map<String, dynamic>);
}

Future<void> saveSize(QuizSize size) =>
    _channel.invokeMethod('saveSize', jsonEncode(size.toJson()));

/// Imported questions if there are any, otherwise the demo set.
Future<String> loadBank() async =>
    await _channel.invokeMethod<String>('loadBank') ??
    await rootBundle.loadString('assets/questions.json');

Future<String?> importedBank() => _channel.invokeMethod<String>('loadBank');
Future<void> saveBank(String? json) => _channel.invokeMethod('saveBank', json);
Future<String?> pickFile() => _channel.invokeMethod<String>('pickFile');
