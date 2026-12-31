import 'package:flutter/material.dart';

import 'bank.dart';
import 'questions.dart';
import 'quiz.dart';
import 'results.dart';
import 'screens.dart';
import 'theme.dart';

const organiserPin = String.fromEnvironment('ORGANISER_PIN', defaultValue: '2468');

/// True when the organiser PIN was entered.
Future<bool> askPin(BuildContext context) async {
  var typed = '';
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Organiser PIN'),
      content: TextField(
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          onChanged: (v) => typed = v),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(c, typed == organiserPin),
            child: const Text('Open')),
      ],
    ),
  );
  return ok == true;
}

/// Asks for the PIN, then opens the organiser screen.
Future<void> openOrganiser(BuildContext context) async {
  if (await askPin(context) && context.mounted) {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const OrganiserScreen()));
  }
}

/// Yes or no question before something is removed.
Future<bool> confirm(
        BuildContext context, String title, String text, String action) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true), child: Text(action)),
        ],
      ),
    ) ??
    false;

class OrganiserScreen extends StatefulWidget {
  const OrganiserScreen({super.key});

  @override
  State<OrganiserScreen> createState() => _OrganiserState();
}

class _OrganiserState extends State<OrganiserScreen> {
  Map<String, int> counts = {};
  bool imported = false;
  String? message;
  final link = TextEditingController();
  String? linkMessage;
  bool testing = false;
  final common = TextEditingController();
  final branch = TextEditingController();
  final minutes = TextEditingController();
  String? sizeMessage;
  List<String> missing = [];

  @override
  void initState() {
    super.initState();
    refresh();
    loadSize().then((s) {
      if (!mounted) return;
      common.text = '${s.common}';
      branch.text = '${s.branch}';
      minutes.text = '${s.minutes}';
    });
    resultsLink().then((l) {
      if (mounted) link.text = l;
    });
  }

  @override
  void dispose() {
    link.dispose();
    common.dispose();
    branch.dispose();
    minutes.dispose();
    super.dispose();
  }

  Future<void> storeLink() async {
    final value = link.text.trim();
    if (!isSheetLink(value)) {
      setState(() => linkMessage =
          'Not saved. The link starts with https://script.google.com and '
          'ends with /exec.');
      return;
    }
    FocusScope.of(context).unfocus();
    await saveLink(value);
    if (!mounted) return;
    setState(() {
      testing = true;
      linkMessage = 'Saved. Testing the link…';
    });
    final ok = await testLink(value);
    if (!mounted) return;
    setState(() {
      testing = false;
      linkMessage = ok
          ? 'Saved. The link works.'
          : 'Saved, but the sheet did not answer. Check that this phone is '
              'online and that access is set to Anyone.';
    });
  }

  Future<void> refresh() async {
    final custom = await importedBank();
    final all = await loadQuestions();
    final size = await loadSize();
    if (!mounted) return;
    setState(() {
      imported = custom != null;
      missing = shortages(all, size);
      counts = {
        for (final b in ['COMMON', ...branches])
          b: all.where((q) => q['branch'] == b).length
      };
    });
  }

  Future<void> storeSize() async {
    // Anything that is not a number is refused by the size check.
    int read(TextEditingController c) => int.tryParse(c.text.trim()) ?? -1;
    final size = QuizSize(
        common: read(common), branch: read(branch), minutes: read(minutes));
    if (size.problem != null) {
      setState(() => sizeMessage = 'Not saved. ${size.problem}.');
      return;
    }
    FocusScope.of(context).unfocus();
    await saveSize(size);
    await refresh();
    if (mounted) setState(() => sizeMessage = 'Quiz size saved');
  }

  Future<void> openQuestions() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const QuestionsScreen()));
    await refresh();
  }

  Future<void> useDemo() async {
    if (imported &&
        !await confirm(context, 'Use demo questions?',
            'Your own questions on this phone will be deleted.', 'Delete')) {
      return;
    }
    await saveBank(null);
    await refresh();
    if (mounted) setState(() => message = 'Using demo questions');
  }

  Widget sizeField(String label, TextEditingController c) => Expanded(
        child: TextField(
            controller: c,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: label)),
      );

  Future<void> import() async {
    if (imported &&
        !await confirm(
            context,
            'Replace the questions?',
            'The file will replace all your questions on this phone.',
            'Choose file')) {
      return;
    }
    String result;
    try {
      final text = await pickFile();
      if (text == null) return;
      await saveBank(bankFromCsv(text));
      result = 'Questions imported';
    } on FormatException catch (e) {
      result = 'Nothing imported.\n${e.message}';
    } catch (_) {
      result = 'Could not read that file. Choose a CSV file.';
    }
    await refresh();
    if (mounted) setState(() => message = result);
  }

  Future<void> reset() async {
    await clearResult();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const DetailsScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            backgroundColor: navy,
            foregroundColor: Colors.white,
            title: const Text('Organiser')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Panel(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(imported ? 'Your questions' : 'Demo questions',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              for (final e in counts.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    Expanded(child: Text(e.key)),
                    Text('${e.value} questions'),
                  ]),
                ),
              if (missing.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text('Not enough questions:\n${missing.join('\n')}',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                    onPressed: openQuestions,
                    icon: const Icon(Icons.edit_note),
                    label: const Text('Add or edit questions')),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          Panel(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Quiz size',
                  style:
                      TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              Row(children: [
                sizeField('Common', common),
                const SizedBox(width: 10),
                sizeField('Branch', branch),
                const SizedBox(width: 10),
                sizeField('Minutes', minutes),
              ]),
              if (sizeMessage != null)
                Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(sizeMessage!)),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                    onPressed: storeSize, child: const Text('Save quiz size')),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          Panel(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Results link',
                  style:
                      TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              TextField(
                  controller: link,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: const InputDecoration(
                      hintText: 'Paste the Google Sheet web app link')),
              if (linkMessage != null)
                Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(linkMessage!)),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                    onPressed: testing ? null : storeLink,
                    child: const Text('Save and test link')),
              ),
            ]),
          ),
          if (message != null)
            Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(message!)),
          const SizedBox(height: 16),
          FilledButton.icon(
              onPressed: import,
              icon: const Icon(Icons.upload_file),
              label: const Text('Import questions (CSV)')),
          const SizedBox(height: 10),
          OutlinedButton(
              onPressed: useDemo,
              child: const Text('Use demo questions')),
          const SizedBox(height: 10),
          OutlinedButton(
              onPressed: reset,
              child: const Text('Reset attempt on this phone')),
        ]),
      );
}
