import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'data/models.dart';
import 'state/app_state.dart';
import 'ui/onboarding.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = await AppState.load();
  runApp(AppScope(state: state, child: const LifeSyncApp()));
}

class LifeSyncApp extends StatelessWidget {
  const LifeSyncApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    return MaterialApp(
      title: 'LifeSync',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Palette.lightPalette),
      darkTheme: buildTheme(Palette.darkPalette),
      themeMode: switch (settings.themeMode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
      },
      home: settings.onboarded ? const Shell() : const Onboarding(),
    );
  }
}
