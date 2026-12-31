import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:placement_pathfinder/main.dart';
import 'package:placement_pathfinder/organiser.dart';
import 'package:placement_pathfinder/progress.dart';
import 'package:placement_pathfinder/questions.dart';
import 'package:placement_pathfinder/quiz.dart';
import 'package:placement_pathfinder/results.dart';
import 'package:placement_pathfinder/screens.dart';

Future<void> loadFont(String family, String file) async {
  final root = Platform.environment['FLUTTER_ROOT']!;
  final bytes = File('$root/bin/cache/artifacts/material_fonts/$file')
      .readAsBytesSync();
  await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes))))
      .load();
}

void main() {
  setUpAll(() async {
    await loadFont('Roboto', 'Roboto-Regular.ttf');
    await loadFont('MaterialIcons', 'MaterialIcons-Regular.otf');
  });

  final paper = buildPaper(
      File('assets/questions.json').readAsStringSync(), 'MECH', '21ME007');
  final screens = <String, Widget>{
    'start': const DetailsScreen(),
    'quiz': QuizScreen(
        name: 'Asha', regNo: '21ME007', branch: 'MECH', paper: paper),
    'paused': PausedScreen(
        progress: Progress(
            name: 'Asha',
            regNo: '21ME007',
            branch: 'MECH',
            paper: paper,
            minutes: 5,
            answers: {0: 1, 1: 2},
            index: 2,
            remaining: 200000,
            strikes: 0,
            resumes: 0)),
    'thankyou': const ThankYouScreen(),
    'organiser': const OrganiserScreen(),
    'questions': const QuestionsScreen(),
    'editor': const QuestionEditor(branch: 'CSE'),
    'result': ResultScreen(
        result: Result(
            attemptId: 'x',
            name: 'Asha',
            regNo: '21ME007',
            branch: 'MECH',
            marks: 6,
            total: 8,
            strikes: 0,
            reason: 'Submitted',
            seconds: 140,
            answers: 'ABCDABCD')),
  };

  for (final entry in screens.entries) {
    testWidgets(entry.key, (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('pathfinder/guard'),
          (call) async => call.method == 'state'
              ? {
                  'airplane': true,
                  'wifi': false,
                  'bluetooth': false,
                  'multiWindow': false,
                  'pinned': true,
                  'focusLosses': 0,
                  'pauses': 0,
                  'online': false,
                  'now': 0,
                }
              : call.method == 'loadLink'
                  ? 'https://script.google.com/macros/s/demo/exec'
                  : null);
      await tester.pumpWidget(PathfinderApp(home: entry.value));
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 500));
      }
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('out/${entry.key}.png'));
      await tester.pumpWidget(const SizedBox());
    });
  }
}
