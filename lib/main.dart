import 'dart:convert';

import 'package:flutter/material.dart';

import 'results.dart';
import 'screens.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A result that was never sent comes back after the app is reopened.
  final saved = await loadResult();
  final pending = saved == null
      ? null
      : Result.fromJson(jsonDecode(saved) as Map<String, dynamic>);
  // A sent attempt stays finished; an unsent one comes back to be sent.
  final Widget home;
  if (pending != null && pending.sent) {
    home = const ThankYouScreen();
  } else if (pending != null && resultsUrl.isNotEmpty) {
    home = ResultScreen(result: pending);
  } else {
    home = const DetailsScreen();
  }
  runApp(PathfinderApp(home: home));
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
