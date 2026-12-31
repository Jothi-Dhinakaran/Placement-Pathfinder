import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:placement_pathfinder/main.dart';
import 'package:placement_pathfinder/progress.dart';
import 'package:placement_pathfinder/quiz.dart';
import 'package:placement_pathfinder/screens.dart';

List<Question> paper() => [
      for (var i = 0; i < 3; i++)
        Question('Text $i', ['w$i', 'x$i', 'y$i', 'z$i'], [2, 0, 3, 1], 1)
    ];

void main() {
  late Map<String, String?> store;
  late int now;

  /// Behaves like MainActivity: a saved result removes the progress.
  void usePhone(WidgetTester tester) {
    store = {};
    now = 0;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('pathfinder/guard'), (call) async {
      switch (call.method) {
        case 'state':
          return {
            'airplane': true,
            'wifi': false,
            'bluetooth': false,
            'multiWindow': false,
            'pinned': true,
            'focusLosses': 0,
            'pauses': 0,
            'online': false,
            'now': now,
          };
        case 'saveProgress':
          store['progress'] = call.arguments as String;
        case 'loadProgress':
          return store['progress'];
        case 'save':
          store['result'] = call.arguments as String;
          store.remove('progress');
        case 'load':
          return store['result'];
      }
      return null;
    });
  }

  Future<void> wait(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  Future<void> enterPin(WidgetTester tester, String pin) async {
    await wait(tester);
    await tester.enterText(find.byType(TextField), pin);
    await tester.tap(find.text('Open'));
    await wait(tester);
  }

  /// Answers one question, uses up time, then closes the app.
  Future<void> interrupt(WidgetTester tester) async {
    await tester.pumpWidget(PathfinderApp(
        home: QuizScreen(
            name: 'Asha',
            regNo: '21CS001',
            branch: 'CSE',
            paper: paper(),
            minutes: 2)));
    await wait(tester);
    await tester.tap(find.text('x0'));
    await tester.tap(find.text('Next'));
    now = 30000;
    await wait(tester);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('a closed quiz resumes with its answers and time',
      (tester) async {
    usePhone(tester);
    await interrupt(tester);
    final saved = (await loadProgress())!;
    expect(saved.answers, {0: 1});
    expect(saved.remaining, 90000);

    final home = await firstScreen();
    expect(home, isA<PausedScreen>());
    // The phone was restarted, so its clock starts again.
    now = 500;
    await tester.pumpWidget(PathfinderApp(home: home));
    await wait(tester);
    expect(find.text('1 of 3 answered'), findsOneWidget);
    expect(find.text('Time left 1:30'), findsOneWidget);

    await tester.tap(find.text('Resume quiz'));
    await enterPin(tester, '0000');
    expect(find.text('Quiz paused'), findsOneWidget);

    await tester.tap(find.text('Resume quiz'));
    await enterPin(tester, '2468');
    expect(find.text('Question 2 of 3'), findsOneWidget);
    expect(find.text('1:30'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await wait(tester);
    await tester.tap(find.text('Submit'));
    await wait(tester);
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.text('Submit')));
    await wait(tester);
    final result = jsonDecode(store['result']!) as Map<String, dynamic>;
    expect(result['answers'], 'B--');
    expect(result['marks'], 1);
    expect(result['seconds'], 30);
    expect(result['reason'], 'Submitted (resumed 1)');
    expect(store['progress'], isNull);
    expect(await firstScreen(), isA<ResultScreen>());
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an invigilator can end a paused quiz', (tester) async {
    usePhone(tester);
    await interrupt(tester);
    await tester.pumpWidget(PathfinderApp(home: await firstScreen()));
    await wait(tester);
    await tester.tap(find.text('End quiz'));
    await enterPin(tester, '2468');
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.text('End quiz')));
    await wait(tester);
    final result = jsonDecode(store['result']!) as Map<String, dynamic>;
    expect(result['reason'], 'Ended by invigilator');
    expect(result['answers'], 'B--');
    expect(find.text('Quiz completed'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
