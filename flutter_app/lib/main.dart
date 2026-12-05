import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'core/theme/app_theme.dart';
import 'presentation/screens/load_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  runApp(const ProviderScope(child: MidnightChefApp()));
}

class MidnightChefApp extends StatelessWidget {
  const MidnightChefApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MidnightChef',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const LoadScreen(),
    );
  }
}
