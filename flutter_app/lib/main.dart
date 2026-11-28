import 'package:flutter/material.dart';

void main() {
  runApp(const MidnightChefApp());
}

class MidnightChefApp extends StatelessWidget {
  const MidnightChefApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MidnightChef — เชฟยามดึก',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFF18181B),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFF97316),
          brightness: Brightness.dark,
        ),
      ),
      home: const Scaffold(
        body: Center(
          child: Text(
            '🍳 MidnightChef — Ready for Milestone 3 UI',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}
