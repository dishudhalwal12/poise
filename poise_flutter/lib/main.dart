// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'client.dart';
import 'core/theme/poise_theme.dart';
import 'features/home/poise_shell_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeClient();
  runApp(const ProviderScope(child: PoiseApp()));
}

class PoiseApp extends StatelessWidget {
  const PoiseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'poise',
      debugShowCheckedModeBanner: false,
      theme: buildPoiseTheme(),
      darkTheme: buildPoiseTheme(),
      themeMode: ThemeMode.dark,
      home: const PoiseShellScreen(),
    );
  }
}
