import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:placement_pathfinder/bank.dart';
import 'package:placement_pathfinder/quiz.dart';
import 'package:placement_pathfinder/results.dart';

void main() {
  final json = File('assets/questions.json').readAsStringSync();

  test('every branch gets a full paper', () {
    for (final b in branches) {
      expect(buildPaper(json, b, '21CS001').length, commonCount + branchCount);
    }
  });

  test('same register number gives the same paper', () {
    List<String> paper() =>
        buildPaper(json, 'MECH', '21me007').map((q) => q.text).toList();
    expect(paper(), paper());
  });

  test('the sample CSV imports', () {
    final bank = bankFromCsv(File('data/questions.csv').readAsStringSync());
    expect(buildPaper(bank, 'PROD', 'x').length, commonCount + branchCount);
  });

  test('quoted commas are kept, bad files are refused', () {
    expect(parseCsv('a,"b, ""c""",d').single, ['a', 'b, "c"', 'd']);
    expect(() => bankFromCsv('wrong,header'), throwsFormatException);
  });

  group('sending', () {
    late HttpServer server;
    Map<String, dynamic>? received;
    var reply = 'OK';

    // Behaves like Apps Script: takes the POST, then redirects to the reply.
    setUp(() async {
      received = null;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        if (request.method == 'POST') {
          received = jsonDecode(await utf8.decoder.bind(request).join())
              as Map<String, dynamic>;
          request.response.statusCode = 302;
          request.response.headers
              .set('location', 'http://127.0.0.1:${server.port}/reply');
        } else {
          request.response.write(reply);
        }
        await request.response.close();
      });
    });
    tearDown(() => server.close(force: true));

    Result sample() => Result(
        attemptId: '21ME007-a1',
        name: 'Asha',
        regNo: '21ME007',
        branch: 'MECH',
        marks: 6,
        total: 8,
        strikes: 1,
        reason: 'Submitted',
        seconds: 140,
        answers: 'ABCD-BCD');

    test('delivers the full result', () async {
      reply = 'OK';
      final url = 'http://127.0.0.1:${server.port}/exec';
      expect(await sendResult(sample(), url: url), isTrue);
      expect(received!['regNo'], '21ME007');
      expect(received!['marks'], 6);
      expect(received!['answers'], 'ABCD-BCD');
    });

    test('an error page does not count as sent', () async {
      reply = '<html>Error</html>';
      final url = 'http://127.0.0.1:${server.port}/exec';
      expect(await sendResult(sample(), url: url), isFalse);
    });
  });

  test('score counts correct answers only', () {
    final paper = buildPaper(json, 'ECE', 'x');
    expect(score(paper, {0: paper[0].answer, 1: (paper[1].answer + 1) % 4}), 1);
  });
}
