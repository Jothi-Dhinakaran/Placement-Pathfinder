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

  @override
  void initState() {
    super.initState();
    refresh();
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
