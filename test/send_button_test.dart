import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:placement_pathfinder/main.dart';
import 'package:placement_pathfinder/results.dart';
import 'package:placement_pathfinder/screens.dart';

const link = 'https://script.google.com/macros/s/demo/exec';

void main() {
  testWidgets('button is off offline, on online, and sends only when tapped',
      (tester) async {
    var online = false;
    final sentTo = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('pathfinder/guard'), (call) async {
      if (call.method == 'loadLink') return link;
      if (call.method != 'state') return null;
      return {
        'airplane': !online,
        'wifi': online,
        'bluetooth': false,
        'multiWindow': false,
        'pinned': false,
        'focusLosses': 0,
        'pauses': 0,
        'online': online,
        'now': 0,
      };
    });
    final result = Result(
        attemptId: 'x',
        name: 'Asha',
        regNo: '21ME007',
        branch: 'MECH',
        marks: 6,
        total: 8,
        strikes: 0,
        reason: 'Submitted',
        seconds: 140,
        answers: 'ABCDABCD');
    await tester.pumpWidget(PathfinderApp(
        home: ResultScreen(
            result: result,
            sender: (r, {String url = ''}) async {
              sentTo.add(url);
              return true;
            })));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    await tester.tap(find.text('Send answers'));
    await tester.pump();
    expect(sentTo, isEmpty);
    expect(find.textContaining('6 / 8'), findsNothing);

    online = true;
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(sentTo, isEmpty);
    await tester.tap(find.text('Send answers'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(sentTo, [link]);
    expect(result.sent, isTrue);
    expect(find.text('Thank you'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('only Apps Script web app links are accepted', () {
    expect(isSheetLink(link), isTrue);
    expect(isSheetLink('https://docs.google.com/spreadsheets/d/x/edit'),
        isFalse);
    expect(isSheetLink('script.google.com/macros/s/x/exec'), isFalse);
  });
}
