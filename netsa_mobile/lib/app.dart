import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'screens/app_shell.dart';

class NetsaApp extends StatelessWidget {
  const NetsaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Netsa',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const AppShell(),
    );
  }
}
