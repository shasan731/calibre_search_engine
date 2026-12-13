import 'package:flutter/material.dart';

import 'app_controller.dart';
import 'ui/search_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = AppController();
  runApp(CalibreApp(controller: controller));
  controller.initialize();
}

class CalibreApp extends StatelessWidget {
  const CalibreApp({super.key, required this.controller});
  final AppController controller;
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Calibre Search',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xff5b4fc7),
            brightness: Brightness.light,
          ),
          useMaterial3: true,
        ),
        darkTheme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xff8f83ff),
            brightness: Brightness.dark,
          ),
          useMaterial3: true,
        ),
        home: SearchScreen(controller: controller),
      );
}
