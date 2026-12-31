import 'dart:async';

import 'package:flutter/material.dart';

import 'bank.dart';
import 'guard.dart';
import 'organiser.dart';
import 'progress.dart';
import 'quiz.dart';
import 'results.dart';
import 'theme.dart';

class DetailsScreen extends StatefulWidget {
  const DetailsScreen({super.key});

  @override
  State<DetailsScreen> createState() => _DetailsState();
}

class _DetailsState extends State<DetailsScreen> {
  final name = TextEditingController();
  final regNo = TextEditingController();
  String branch = branches.first;
  String? error;
  DeviceState? device;
  Timer? poll;
  bool starting = false;

  @override
  void initState() {
    super.initState();
    refresh();
    poll = Timer.periodic(const Duration(seconds: 1), (_) => refresh());
  }

  @override
  void dispose() {
    poll?.cancel();
    name.dispose();
    regNo.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    final s = await deviceState();
    if (mounted) setState(() => device = s);
  }

  Future<void> start() async {
    if (name.text.trim().isEmpty || regNo.text.trim().isEmpty) {
      setState(() => error = 'Enter your name and register number');
      return;
    }
    setState(() {
      starting = true;
      error = null;
    });
    var state = await deviceState();
    if (state.problems.isEmpty) {
      final size = await loadSize();
      final missing = shortages(await loadQuestions(), size,
          groups: ['COMMON', branch]);
      if (missing.isNotEmpty) {
        if (!mounted) return;
        setState(() {
          starting = false;
          error = 'The questions are not ready. Please call the organiser.';
        });
        return;
      }
      final paper = buildPaper(await loadBank(), branch, regNo.text, size);
      state = await pinAndWait();
      if (!mounted) return;
      if (state.pinned) {
        await Future.delayed(const Duration(seconds: 1));
        if (!mounted) return;
        await Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => QuizScreen(
                name: name.text.trim(),
                regNo: regNo.text.trim(),
                branch: branch,
                paper: paper,
                minutes: size.minutes)));
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      starting = false;
      error = state.problems.isEmpty
          ? 'Screen pinning is required to start'
          : state.problems.first;
    });
  }

  Widget checkRow(String label, bool ok) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(ok ? Icons.check_circle : Icons.cancel,
              color: ok ? green : Theme.of(context).colorScheme.error),
          const SizedBox(width: 10),
          Expanded(child: Text(label)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final d = device;
    final ready = d != null && d.problems.isEmpty;
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        GestureDetector(
          onLongPress: () => openOrganiser(context),
          child: const Banner2(
              title: 'Placement Pathfinder', subtitle: 'Aptitude round'),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                    labelText: 'Name',
                    prefixIcon: Icon(Icons.person_outline))),
            const SizedBox(height: 14),
            TextField(
                controller: regNo,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                    labelText: 'Register number',
                    prefixIcon: Icon(Icons.badge_outlined))),
            const SizedBox(height: 18),
            const Text('Branch',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              for (final b in branches)
                ChoiceChip(
                    label: Text(b),
                    selected: branch == b,
                    onSelected: (_) => setState(() => branch = b)),
            ]),
            const SizedBox(height: 18),
            Panel(
              child: Column(children: [
                checkRow('Airplane mode on', d?.airplane ?? false),
                checkRow('Wi-Fi off', d != null && !d.wifi),
                checkRow('Bluetooth off', d != null && !d.bluetooth),
                checkRow('Full screen, no split view',
                    d != null && !d.multiWindow),
              ]),
            ),
            const SizedBox(height: 12),
            const Text(
                'Turn Circle to Search off. Leaving the app or unpinning '
                'ends the quiz.'),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: ready && !starting ? start : null,
                  child: Text(ready ? 'Start quiz' : 'Complete the checks')),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Shown when the app was closed during a quiz. Only an invigilator can
/// continue or end the attempt. The clock is stopped meanwhile.
class PausedScreen extends StatefulWidget {
  const PausedScreen({super.key, required this.progress});

  final Progress progress;

  @override
  State<PausedScreen> createState() => _PausedState();
}

class _PausedState extends State<PausedScreen> {
  DeviceState? device;
  Timer? poll;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    refresh();
    poll = Timer.periodic(const Duration(seconds: 1), (_) => refresh());
  }

  @override
  void dispose() {
    poll?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    final s = await deviceState();
    if (mounted) setState(() => device = s);
  }

  Future<void> resume() async {
    if (!await askPin(context) || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    final state = await pinAndWait();
    if (state.pinned) await Future.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    if (!state.pinned) {
      setState(() {
        busy = false;
        error = 'Screen pinning is required to continue';
      });
      return;
    }
    final p = widget.progress;
    await Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => QuizScreen(
            name: p.name,
            regNo: p.regNo,
            branch: p.branch,
            paper: p.paper,
            minutes: p.minutes,
            resumeFrom: p)));
  }

  Future<void> end() async {
    if (!await askPin(context) || !mounted) return;
    if (!await confirm(context, 'End this quiz?',
        'The saved answers will be kept and can be sent.', 'End quiz')) {
      return;
    }
    final result = widget.progress.toResult('Ended by invigilator');
    await saveResult(result);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => ResultScreen(result: result)),
        (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.progress;
    final problems = device?.problems ?? const <String>[];
    final ready = device != null && problems.isEmpty && !busy;
    final seconds = (p.remaining / 1000).ceil();
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: ListView(padding: EdgeInsets.zero, children: [
          GestureDetector(
            onLongPress: () => openOrganiser(context),
            child: const Banner2(
                title: 'Quiz paused',
                subtitle: 'Raise your hand and call an invigilator'),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              Panel(
                child: Column(children: [
                  const Text('Your answers are saved',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Text(p.name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('${p.regNo} · ${p.branch}'),
                  const SizedBox(height: 10),
                  Text('${p.answers.length} of ${p.paper.length} answered'),
                  Text('Time left ${clockText(seconds)}'),
                ]),
              ),
              const SizedBox(height: 16),
              for (final problem in problems) Text(problem),
              if (error != null)
                Text(error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                    onPressed: ready ? resume : null,
                    child: const Text('Resume quiz')),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                    onPressed: busy ? null : end,
                    child: const Text('End quiz')),
              ),
              const SizedBox(height: 12),
              const Text('Both buttons need the organiser PIN.'),
            ]),
          ),
        ]),
      ),
    );
  }
}

String clockText(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

class QuizScreen extends StatefulWidget {
  const QuizScreen(
      {super.key,
      required this.name,
      required this.regNo,
      required this.branch,
      required this.paper,
      this.minutes = quizMinutes,
      this.resumeFrom});

  final String name, regNo, branch;
  final List<Question> paper;
  final int minutes;
  final Progress? resumeFrom;

  @override
  State<QuizScreen> createState() => _QuizState();
}

class _QuizState extends State<QuizScreen> {
  late final Progress? from = widget.resumeFrom;
  late final answers = <int, int>{...?from?.answers};
  late int index = from?.index ?? 0;
  late final int startMs = from?.remaining ?? widget.minutes * 60 * 1000;
  late int remaining = startMs;
  late int strikes = from?.strikes ?? 0;
  int? savedAt;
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
    final left = startMs - (s.now - base.now);
    final lost = (from?.strikes ?? 0) + s.focusLosses - base.focusLosses;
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
    // Answers are saved at once; the clock every 5 seconds.
    if (savedAt == null || savedAt! - left >= 5000) store();
  }

  Progress get snapshot => Progress(
      name: widget.name,
      regNo: widget.regNo,
      branch: widget.branch,
      paper: widget.paper,
      minutes: widget.minutes,
      answers: answers,
      index: index,
      remaining: remaining,
      strikes: strikes,
      resumes: from == null ? 0 : from!.resumes + 1);

  void store() {
    if (done) return;
    savedAt = remaining;
    saveProgress(snapshot);
  }

  Future<void> finish(String reason) async {
    if (done) return;
    done = true;
    timer?.cancel();
    final result = snapshot.toResult(reason);
    await saveResult(result);
    await unpin();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => ResultScreen(result: result)),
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

  Widget option(int shown, int original, String text) {
    final picked = answers[index] == original;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: picked ? const Color(0xFFE5EBFF) : Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
                color: picked ? blue : const Color(0xFFE3E7F2),
                width: picked ? 2 : 1)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            setState(() => answers[index] = original);
            store();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              CircleAvatar(
                  radius: 16,
                  backgroundColor: picked ? blue : paper,
                  foregroundColor: picked ? Colors.white : navy,
                  child: Text('ABCD'[shown])),
              const SizedBox(width: 14),
              Expanded(
                  child: Text(text, style: const TextStyle(fontSize: 16))),
            ]),
          ),
        ),
      ),
    );
  }

  Widget dot(int i) {
    final answered = answers.containsKey(i);
    return InkWell(
      onTap: () => setState(() => index = i),
      customBorder: const CircleBorder(),
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: answered ? green : Colors.white,
            border: Border.all(
                color: i == index ? blue : const Color(0xFFD9DEEC),
                width: i == index ? 3 : 1)),
        child: Text('${i + 1}',
            style: TextStyle(color: answered ? Colors.white : navy)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.paper[index];
    final seconds = (remaining / 1000).ceil();
    final clock = clockText(seconds);
    final last = index == widget.paper.length - 1;
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: navy,
          foregroundColor: Colors.white,
          title: Text('Question ${index + 1} of ${widget.paper.length}',
              style: const TextStyle(fontSize: 18)),
          actions: [
            Container(
              margin: const EdgeInsets.only(right: 16),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                  color: seconds <= 60 ? Colors.redAccent : amber,
                  borderRadius: BorderRadius.circular(20)),
              child: Text(clock,
                  style: const TextStyle(
                      color: navy, fontWeight: FontWeight.w800)),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: LinearProgressIndicator(
                value: answers.length / widget.paper.length,
                color: amber,
                backgroundColor: Colors.white24),
          ),
        ),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Wrap(spacing: 6, runSpacing: 8, children: [
            for (var i = 0; i < widget.paper.length; i++) dot(i)
          ]),
          const SizedBox(height: 18),
          Panel(
              child: Text(q.text,
                  style: const TextStyle(
                      fontSize: 19, fontWeight: FontWeight.w600))),
          for (var i = 0; i < q.order.length; i++)
            option(i, q.order[i], q.options[q.order[i]]),
        ]),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(
                child: OutlinedButton(
                    onPressed:
                        index == 0 ? null : () => setState(() => index--),
                    child: const Text('Previous')),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                    onPressed: last
                        ? confirmSubmit
                        : () => setState(() => index++),
                    child: Text(last ? 'Submit' : 'Next')),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.result, this.sender = sendResult});

  final Result result;
  final Future<bool> Function(Result, {String url}) sender;

  @override
  State<ResultScreen> createState() => _ResultState();
}

class _ResultState extends State<ResultScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController glow = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);
  Timer? poll;
  bool online = false;
  String url = '';
  bool sending = false;
  String? message;

  @override
  void initState() {
    super.initState();
    loadLink();
    checkInternet();
    poll = Timer.periodic(const Duration(seconds: 1), (_) => checkInternet());
  }

  @override
  void dispose() {
    poll?.cancel();
    glow.dispose();
    super.dispose();
  }

  Future<void> checkInternet() async {
    final s = await deviceState();
    if (!mounted) return;
    setState(() => online = s.online);
  }

  Future<void> loadLink() async {
    final saved = await resultsLink();
    if (mounted) setState(() => url = saved);
  }

  Future<void> organiser() async {
    await openOrganiser(context);
    if (mounted) await loadLink();
  }

  Future<void> send() async {
    setState(() {
      sending = true;
      message = null;
    });
    final ok = await widget.sender(widget.result, url: url);
    if (ok) {
      widget.result.sent = true;
      await saveResult(widget.result);
    }
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const ThankYouScreen()),
          (_) => false);
      return;
    }
    setState(() {
      sending = false;
      message = 'Not sent. Check the internet and tap Send answers again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final setUp = url.isNotEmpty;
    final enabled = setUp && online && !sending;
    final hint = !setUp
        ? 'The results link is missing. Please call the organiser.'
        : online
            ? 'You are online. Tap Send answers to finish.'
            : 'Turn airplane mode off and connect to the internet, then tap '
                'Send answers.';
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: ListView(padding: EdgeInsets.zero, children: [
          GestureDetector(
            onLongPress: organiser,
            child: Banner2(title: 'Quiz completed', subtitle: r.reason),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              Panel(
                child: Column(children: [
                  const Icon(Icons.task_alt, color: green, size: 56),
                  const SizedBox(height: 10),
                  const Text('Your answers are saved',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Text(r.name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('${r.regNo} · ${r.branch}'),
                ]),
              ),
              const SizedBox(height: 20),
              Text(hint, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              AnimatedBuilder(
                animation: glow,
                builder: (context, child) => Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      if (enabled)
                        BoxShadow(
                            color: amber.withAlpha(120 + (glow.value * 135).round()),
                            blurRadius: 8 + glow.value * 20,
                            spreadRadius: 1 + glow.value * 3),
                    ],
                  ),
                  child: child,
                ),
                child: FilledButton.icon(
                    onPressed: enabled ? send : null,
                    icon: const Icon(Icons.cloud_upload),
                    label: Text(sending ? 'Sending…' : 'Send answers')),
              ),
              if (message != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(message!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class ThankYouScreen extends StatelessWidget {
  const ThankYouScreen({super.key});

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: navy,
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onLongPress: () => openOrganiser(context),
            child: const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.verified, color: amber, size: 88),
                  SizedBox(height: 24),
                  Text('Thank you',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.w800)),
                  SizedBox(height: 12),
                  Text(
                      'Your answers have been submitted. The aptitude round is '
                      'complete. All the best for your placements.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 16)),
                ]),
              ),
            ),
          ),
        ),
      );
}
