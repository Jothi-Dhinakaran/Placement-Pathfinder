import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:placement_pathfinder/bank.dart';
import 'package:placement_pathfinder/main.dart';
import 'package:placement_pathfinder/organiser.dart';
import 'package:placement_pathfinder/questions.dart';
import 'package:placement_pathfinder/quiz.dart';

Map<String, dynamic> question(String id, String branch) => {
      'id': id,
      'branch': branch,
      'question': 'Question $id',
      'options': ['1', '2', '3', '4'],
      'answer': 0,
    };

void main() {
  late Map<String, String?> store;

  /// Keeps what the app saves, like the phone's storage.
  void usePhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('pathfinder/guard'), (call) async {
      switch (call.method) {
        case 'loadBank':
          return store['bank'];
        case 'saveBank':
          store['bank'] = call.arguments as String?;
        case 'loadSize':
          return store['size'];
        case 'saveSize':
          store['size'] = call.arguments as String?;
      }
      return null;
    });
  }

  List<dynamic> saved() => jsonDecode(store['bank']!) as List;

  setUp(() => store = {'bank': '[]'});

  testWidgets('add two questions, then edit and delete', (tester) async {
    usePhone(tester);
    await tester.pumpWidget(const PathfinderApp(home: QuestionsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CSE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add question'));
    await tester.pumpAndSettle();

    Future<void> fill(String text) async {
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), text);
      for (var i = 0; i < 4; i++) {
        await tester.enterText(fields.at(i + 1), 'Option $i');
      }
    }

    // Without a correct answer nothing is saved.
    await fill('First');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Choose the correct answer'), findsOneWidget);
    expect(saved(), isEmpty);

    await tester.tap(find.text('C'));
    await tester.tap(find.text('Save and add another'));
    await tester.pumpAndSettle();
    expect(saved().single['id'], 'CSE-001');
    expect(saved().single['branch'], 'CSE');
    expect(saved().single['answer'], 2);

    await fill('Second');
    await tester.tap(find.text('A'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(saved().map((q) => q['id']), ['CSE-001', 'CSE-002']);

    await tester.tap(find.text('First'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'First, fixed');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(saved().first['question'], 'First, fixed');
    expect(saved().first['answer'], 2);
    expect(saved().length, 2);

    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(saved().single['id'], 'CSE-002');
  });

  testWidgets('quiz size is checked, saved and compared with the questions',
      (tester) async {
    usePhone(tester);
    store['bank'] = jsonEncode([question('COMMON-001', 'COMMON')]);
    await tester.pumpWidget(const PathfinderApp(home: OrganiserScreen()));
    await tester.pumpAndSettle();

    final minutes = find.widgetWithText(TextField, 'Minutes');
    await tester.enterText(minutes, '0');
    await tester.tap(find.text('Save quiz size'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Not saved'), findsOneWidget);
    expect(store['size'], isNull);

    await tester.enterText(find.widgetWithText(TextField, 'Common'), '20');
    await tester.enterText(find.widgetWithText(TextField, 'Branch'), '10');
    await tester.enterText(minutes, '30');
    await tester.tap(find.text('Save quiz size'));
    await tester.pumpAndSettle();
    expect(jsonDecode(store['size']!),
        {'common': 20, 'branch': 10, 'minutes': 30});
    expect(find.textContaining('COMMON has 1 of 20 questions'), findsOneWidget);
  });

  test('the paper follows the chosen size', () {
    final bank = [
      for (var i = 0; i < 9; i++) question('COMMON-$i', 'COMMON'),
      for (var i = 0; i < 9; i++) question('ECE-$i', 'ECE'),
    ];
    const size = QuizSize(common: 7, branch: 4, minutes: 12);
    expect(buildPaper(jsonEncode(bank), 'ECE', 'x', size).length, 11);
    expect(shortages(bank, size, groups: ['COMMON', 'ECE']), isEmpty);
    expect(shortages(bank, size, groups: ['CSE']), ['CSE has 0 of 4 questions']);
  });
}
