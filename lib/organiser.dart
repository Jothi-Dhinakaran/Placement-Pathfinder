import 'dart:convert';

import 'package:flutter/material.dart';

import 'bank.dart';
import 'quiz.dart';
import 'results.dart';
import 'screens.dart';
import 'theme.dart';

const organiserPin = String.fromEnvironment('ORGANISER_PIN', defaultValue: '2468');

/// Asks for the PIN, then opens the organiser screen.
Future<void> openOrganiser(BuildContext context) async {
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
  if (ok == true && context.mounted) {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const OrganiserScreen()));
  }
}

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

  @override
  void initState() {
    super.initState();
    refresh();
    resultsLink().then((l) {
      if (mounted) link.text = l;
    });
  }

  @override
  void dispose() {
    link.dispose();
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
    final all = jsonDecode(await loadBank()) as List;
    if (!mounted) return;
    setState(() {
      imported = custom != null;
      counts = {
        for (final b in ['COMMON', ...branches])
          b: all.where((q) => q['branch'] == b).length
      };
    });
  }

  Future<void> import() async {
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
              Text(imported ? 'Imported question set' : 'Demo question set',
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
              onPressed: () async {
                await saveBank(null);
                await refresh();
                if (mounted) setState(() => message = 'Using demo questions');
              },
              child: const Text('Use demo questions')),
          const SizedBox(height: 10),
          OutlinedButton(
              onPressed: reset,
              child: const Text('Reset attempt on this phone')),
        ]),
      );
}
