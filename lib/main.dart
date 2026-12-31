import 'dart:convert';

import 'package:flutter/material.dart';

import 'progress.dart';
import 'results.dart';
import 'screens.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(PathfinderApp(home: await firstScreen()));
}

Future<Widget> firstScreen() async {
  // A result that was never sent comes back after the app is reopened.
  final saved = await loadResult();
  final pending = saved == null
      ? null
      : Result.fromJson(jsonDecode(saved) as Map<String, dynamic>);
  // A sent attempt stays finished; an unsent one comes back to be sent.
  if (pending != null) {
    return pending.sent
        ? const ThankYouScreen()
        : ResultScreen(result: pending);
  }
  // The app closed during a quiz.
  final progress = await loadProgress();
  return progress == null
      ? const DetailsScreen()
      : PausedScreen(progress: progress);
}

class PathfinderApp extends StatelessWidget {
  const PathfinderApp({super.key, required this.home});

  final Widget home;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Placement Pathfinder',
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        home: home,
      );
}
