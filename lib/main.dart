import 'package:flutter/material.dart';

import 'screens.dart';

void main() => runApp(const PathfinderApp());

class PathfinderApp extends StatelessWidget {
  const PathfinderApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Placement Pathfinder',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        home: const DetailsScreen(),
      );
}
