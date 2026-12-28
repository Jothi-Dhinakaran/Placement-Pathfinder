import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'guard.dart';
import 'quiz.dart';

class DetailsScreen extends StatefulWidget {
  const DetailsScreen({super.key});

  @override
  State<DetailsScreen> createState() => _DetailsState();
}

class _DetailsState extends State<DetailsScreen> {
  final name = TextEditingController();
  final regNo = TextEditingController();
  String branch = branches.first;
  List<String> problems = const [];
  bool starting = false;

  Future<void> start() async {
    if (name.text.trim().isEmpty || regNo.text.trim().isEmpty) {
      setState(() => problems = const ['Enter your name and register number']);
      return;
    }
    setState(() => starting = true);
    var state = await deviceState();
    if (state.problems.isEmpty) {
      final json = await rootBundle.loadString('assets/questions.json');
      final paper = buildPaper(json, branch, regNo.text);
      await pin();
      // Wait for the student to accept Android's pinning prompt.
      for (var i = 0; i < 60 && !state.pinned; i++) {
        await Future.delayed(const Duration(milliseconds: 500));
        state = await deviceState();
      }
      if (!mounted) return;
      if (state.pinned) {
        await Future.delayed(const Duration(seconds: 1));
        if (!mounted) return;
        await Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => QuizScreen(
                name: name.text.trim(),
                regNo: regNo.text.trim(),
                branch: branch,
                paper: paper)));
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      starting = false;
      problems = state.problems.isEmpty
          ? const ['Screen pinning is required to start']
          : state.problems;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Placement Pathfinder')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name')),
          TextField(
              controller: regNo,
              decoration: const InputDecoration(labelText: 'Register number')),
          DropdownButtonFormField<String>(
            value: branch,
            decoration: const InputDecoration(labelText: 'Branch'),
            items: [
              for (final b in branches)
                DropdownMenuItem(value: b, child: Text(b))
            ],
            onChanged: (b) => branch = b!,
          ),
          const SizedBox(height: 20),
          const Text(
              'Before starting: airplane mode on, Wi-Fi and Bluetooth off, '
              'Circle to Search off. Leaving the app or unpinning ends the quiz.'),
          for (final p in problems)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(p,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 20),
          FilledButton(
              onPressed: starting ? null : start,
              child: const Text('Start quiz')),
        ]),
      );
}

class QuizScreen extends StatefulWidget {
  const QuizScreen(
      {super.key,
      required this.name,
      required this.regNo,
      required this.branch,
      required this.paper});

  final String name, regNo, branch;
  final List<Question> paper;

  @override
  State<QuizScreen> createState() => _QuizState();
}

class _QuizState extends State<QuizScreen> {
  final answers = <int, int>{};
  int index = 0;
  int remaining = durationMs;
  int strikes = 0;
  DeviceState? baseline;
  Timer? timer;
  bool checking = false;
  bool done = false;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(milliseconds: 500), (_) => check());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> check() async {
    if (checking || done) return;
    checking = true;
    final s = await deviceState();
    checking = false;
    if (!mounted || done) return;
    final base = baseline ??= s;
    final left = durationMs - (s.now - base.now);
    final lost = s.focusLosses - base.focusLosses;
    if (s.pauses > base.pauses) return finish('Left the app');
    if (!s.pinned) return finish('Screen was unpinned');
    if (s.problems.isNotEmpty) return finish(s.problems.first);
    if (lost >= maxStrikes) return finish('Too many interruptions');
    if (left <= 0) return finish('Time up');
    if (lost > strikes) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Warning $lost of $maxStrikes: stay on the quiz')));
    }
    setState(() {
      remaining = left;
      strikes = lost;
    });
  }

  Future<void> finish(String reason) async {
    if (done) return;
    done = true;
    timer?.cancel();
    await unpin();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
            builder: (_) => ResultScreen(
                who: '${widget.name} · ${widget.regNo} · ${widget.branch}',
                reason: reason,
                marks: score(widget.paper, answers),
                total: widget.paper.length,
                strikes: strikes)),
        (_) => false);
  }

  Future<void> confirmSubmit() async {
    final left = widget.paper.length - answers.length;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Submit the quiz?'),
        content: Text('$left unanswered'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Go back')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Submit')),
        ],
      ),
    );
    if (yes == true) await finish('Submitted');
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.paper[index];
    final seconds = (remaining / 1000).ceil();
    final clock = '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    final last = index == widget.paper.length - 1;
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
            automaticallyImplyLeading: false,
            title: Text('Question ${index + 1} of ${widget.paper.length}'),
            actions: [
              Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Center(child: Text(clock)))
            ]),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Text(q.text, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          for (final o in q.order)
            RadioListTile<int>(
              title: Text(q.options[o]),
              value: o,
              groupValue: answers[index],
              onChanged: (v) => setState(() => answers[index] = v!),
            ),
        ]),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              TextButton(
                  onPressed: index == 0 ? null : () => setState(() => index--),
                  child: const Text('Previous')),
              const Spacer(),
              if (!last)
                TextButton(
                    onPressed: () => setState(() => index++),
                    child: const Text('Next')),
              const SizedBox(width: 8),
              FilledButton(
                  onPressed: confirmSubmit, child: const Text('Submit')),
            ]),
          ),
        ),
      ),
    );
  }
}

class ResultScreen extends StatelessWidget {
  const ResultScreen(
      {super.key,
      required this.who,
      required this.reason,
      required this.marks,
      required this.total,
      required this.strikes});

  final String who, reason;
  final int marks, total, strikes;

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: Scaffold(
          body: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(who),
              const SizedBox(height: 16),
              Text('$marks / $total',
                  style: Theme.of(context).textTheme.displayMedium),
              const SizedBox(height: 16),
              Text('Ended: $reason'),
              Text('Warnings: $strikes'),
            ]),
          ),
        ),
      );
}
