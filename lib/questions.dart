import 'dart:convert';

import 'package:flutter/material.dart';

import 'bank.dart';
import 'organiser.dart';
import 'quiz.dart';
import 'theme.dart';

/// Lists the questions on this phone, one branch at a time.
class QuestionsScreen extends StatefulWidget {
  const QuestionsScreen({super.key});

  @override
  State<QuestionsScreen> createState() => _QuestionsState();
}

class _QuestionsState extends State<QuestionsScreen> {
  List<Map<String, dynamic>>? bank;
  bool demo = false;
  String branch = 'COMMON';

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final custom = await importedBank();
    final all = await loadQuestions();
    if (!mounted) return;
    setState(() {
      demo = custom == null;
      bank = all;
    });
  }

  Future<void> startEmpty() async {
    await saveBank('[]');
    await refresh();
  }

  Future<void> edit([Map<String, dynamic>? question]) async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => QuestionEditor(branch: branch, question: question)));
    await refresh();
  }

  Future<void> remove(Map<String, dynamic> question) async {
    if (!await confirm(context, 'Delete this question?',
        question['question'] as String, 'Delete')) {
      return;
    }
    final all = await loadQuestions();
    all.removeWhere((q) => q['id'] == question['id']);
    await saveBank(jsonEncode(all));
    await refresh();
  }

  @override
  Widget build(BuildContext context) {
    final all = bank;
    final shown = [
      for (final q in all ?? <Map<String, dynamic>>[])
        if (q['branch'] == branch) q
    ];
    return Scaffold(
      appBar: AppBar(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          title: const Text('Questions')),
      floatingActionButton: all == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => edit(),
              icon: const Icon(Icons.add),
              label: const Text('Add question')),
      body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
          children: [
            if (demo) ...[
              Panel(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('These are the demo questions. Clear them '
                          'before adding your own.'),
                      const SizedBox(height: 10),
                      OutlinedButton(
                          onPressed: startEmpty,
                          child: const Text('Clear demo questions')),
                    ]),
              ),
              const SizedBox(height: 16),
            ],
            Wrap(spacing: 8, children: [
              for (final b in ['COMMON', ...branches])
                ChoiceChip(
                    label: Text(b),
                    selected: branch == b,
                    onSelected: (_) => setState(() => branch = b)),
            ]),
            const SizedBox(height: 12),
            if (all != null && shown.isEmpty)
              const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text('No questions here yet')),
            for (final (i, q) in shown.indexed)
              Card(
                color: Colors.white,
                child: ListTile(
                  onTap: () => edit(q),
                  leading: Text('${i + 1}'),
                  title: Text(q['question'] as String),
                  subtitle: Text('Answer: '
                      '${(q['options'] as List)[q['answer'] as int]}'),
                  trailing: IconButton(
                      tooltip: 'Delete',
                      onPressed: () => remove(q),
                      icon: const Icon(Icons.delete_outline)),
                ),
              ),
          ]),
    );
  }
}

/// Form for one question. Edits [question], or adds a new one when it is null.
class QuestionEditor extends StatefulWidget {
  const QuestionEditor({super.key, required this.branch, this.question});

  final String branch;
  final Map<String, dynamic>? question;

  @override
  State<QuestionEditor> createState() => _EditorState();
}

class _EditorState extends State<QuestionEditor> {
  late String branch = widget.branch;
  final text = TextEditingController();
  final options = List.generate(4, (_) => TextEditingController());
  int? answer;
  String? message;
  bool failed = false;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final q = widget.question;
    if (q == null) return;
    branch = q['branch'] as String;
    text.text = q['question'] as String;
    answer = q['answer'] as int;
    for (var i = 0; i < 4; i++) {
      options[i].text = (q['options'] as List)[i] as String;
    }
  }

  @override
  void dispose() {
    text.dispose();
    for (final o in options) {
      o.dispose();
    }
    super.dispose();
  }

  Future<void> save({required bool another}) async {
    final values = [for (final o in options) o.text.trim()];
    final problem = questionProblem(text.text.trim(), values, answer);
    if (problem != null) {
      setState(() {
        failed = true;
        message = problem;
      });
      return;
    }
    setState(() => saving = true);
    final bank = await loadQuestions();
    final old = widget.question;
    final at = old == null ? -1 : bank.indexWhere((q) => q['id'] == old['id']);
    final entry = <String, dynamic>{
      'id': at < 0 ? nextId(bank, branch) : old!['id'],
      'branch': branch,
      'question': text.text.trim(),
      'options': values,
      'answer': answer,
    };
    if (at < 0) {
      bank.add(entry);
    } else {
      bank[at] = entry;
    }
    await saveBank(jsonEncode(bank));
    if (!mounted) return;
    if (!another) return Navigator.of(context).pop();
    text.clear();
    for (final o in options) {
      o.clear();
    }
    setState(() {
      saving = false;
      failed = false;
      answer = null;
      message = 'Saved. Enter the next question.';
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            backgroundColor: navy,
            foregroundColor: Colors.white,
            title: Text(
                widget.question == null ? 'Add question' : 'Edit question')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Wrap(spacing: 8, children: [
            for (final b in ['COMMON', ...branches])
              ChoiceChip(
                  label: Text(b),
                  selected: branch == b,
                  onSelected: (_) => setState(() => branch = b)),
          ]),
          const SizedBox(height: 16),
          TextField(
              controller: text,
              minLines: 2,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Question')),
          for (var i = 0; i < 4; i++) ...[
            const SizedBox(height: 12),
            TextField(
                controller: options[i],
                decoration:
                    InputDecoration(labelText: 'Option ${'ABCD'[i]}')),
          ],
          const SizedBox(height: 18),
          const Text('Correct answer',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (var i = 0; i < 4; i++)
              ChoiceChip(
                  label: Text('ABCD'[i]),
                  selected: answer == i,
                  onSelected: (_) => setState(() => answer = i)),
          ]),
          if (message != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(message!,
                  style: TextStyle(
                      color: failed
                          ? Theme.of(context).colorScheme.error
                          : green)),
            ),
          const SizedBox(height: 18),
          FilledButton(
              onPressed: saving ? null : () => save(another: false),
              child: const Text('Save')),
          if (widget.question == null) ...[
            const SizedBox(height: 10),
            OutlinedButton(
                onPressed: saving ? null : () => save(another: true),
                child: const Text('Save and add another')),
          ],
        ]),
      );
}
