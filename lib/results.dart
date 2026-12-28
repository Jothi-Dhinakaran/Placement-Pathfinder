import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// Optional built-in web app address, used when no link was pasted in the app.
const resultsUrl = String.fromEnvironment('RESULTS_URL');

const _channel = MethodChannel('pathfinder/guard');

class Result {
  Result({
    required this.attemptId,
    required this.name,
    required this.regNo,
    required this.branch,
    required this.marks,
    required this.total,
    required this.strikes,
    required this.reason,
    required this.seconds,
    required this.answers,
    this.sent = false,
  });

  Result.fromJson(Map<String, dynamic> m)
      : attemptId = m['attemptId'] as String,
        name = m['name'] as String,
        regNo = m['regNo'] as String,
        branch = m['branch'] as String,
        marks = m['marks'] as int,
        total = m['total'] as int,
        strikes = m['strikes'] as int,
        reason = m['reason'] as String,
        seconds = m['seconds'] as int,
        answers = m['answers'] as String,
        sent = m['sent'] as bool;

  final String attemptId, name, regNo, branch, reason, answers;
  final int marks, total, strikes, seconds;
  bool sent;

  Map<String, dynamic> toJson() => {
        'attemptId': attemptId,
        'name': name,
        'regNo': regNo,
        'branch': branch,
        'marks': marks,
        'total': total,
        'strikes': strikes,
        'reason': reason,
        'seconds': seconds,
        'answers': answers,
        'sent': sent,
      };
}

Future<void> saveResult(Result r) =>
    _channel.invokeMethod('save', jsonEncode(r.toJson()));

Future<String?> loadResult() => _channel.invokeMethod<String>('load');

Future<void> clearResult() => _channel.invokeMethod('clearResult');

/// The link pasted by the organiser, otherwise the built-in one.
Future<String> resultsLink() async =>
    await _channel.invokeMethod<String>('loadLink') ?? resultsUrl;

Future<void> saveLink(String link) => _channel.invokeMethod('saveLink', link);

bool isSheetLink(String link) {
  final uri = Uri.tryParse(link);
  return uri != null &&
      uri.scheme == 'https' &&
      uri.host == 'script.google.com' &&
      uri.path.endsWith('/exec');
}

/// Opens the link and checks that our script answers.
Future<bool> testLink(String link) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    Future<bool> run() async {
      final response = await (await client.getUrl(Uri.parse(link))).close();
      final body = await response.transform(utf8.decoder).join();
      return body.trim() == 'Placement Pathfinder is ready';
    }

    return await run().timeout(const Duration(seconds: 20));
  } catch (_) {
    return false;
  } finally {
    client.close(force: true);
  }
}

/// Returns true only when the sheet script answers OK.
Future<bool> sendResult(Result r, {String url = resultsUrl}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    Future<bool> run() async {
      final request = await client.postUrl(Uri.parse(url));
      request.followRedirects = false;
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(jsonEncode(r.toJson())));
      var response = await request.close();
      // Apps Script replies with a redirect to the script's output.
      final next = response.headers.value(HttpHeaders.locationHeader);
      if (response.statusCode == 302 && next != null) {
        await response.drain<void>();
        response = await (await client.getUrl(Uri.parse(next))).close();
      }
      final body = await response.transform(utf8.decoder).join();
      return response.statusCode == 200 && body.trim() == 'OK';
    }

    return await run().timeout(const Duration(seconds: 30));
  } catch (_) {
    return false;
  } finally {
    client.close(force: true);
  }
}
