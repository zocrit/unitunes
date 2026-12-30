import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'pages/home_page.dart';
import 'prefs_keys.dart';
import 'services/share_intents.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // before runApp so the home page doesn't flash
  final share = await initialShare();
  runApp(
    MyApp(prefs: await SharedPreferences.getInstance(), initialShare: share),
  );
}

class MyApp extends StatefulWidget {
  final SharedPreferences prefs;
  final Share? initialShare;

  const MyApp({super.key, required this.prefs, required this.initialShare});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late ThemeMode _themeMode =
      ThemeMode.values.asNameMap()[widget.prefs.getString(kThemeModeKey)] ??
      ThemeMode.system;

  void _setThemeMode(ThemeMode mode) {
    setState(() => _themeMode = mode);
    widget.prefs.setString(kThemeModeKey, mode.name);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'UniTunes',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      themeMode: _themeMode,
      home: HomePage(
        prefs: widget.prefs,
        initialShare: widget.initialShare,
        themeMode: _themeMode,
        onThemeModeChanged: _setThemeMode,
      ),
    );
  }
}
