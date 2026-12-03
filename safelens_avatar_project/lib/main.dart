import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

void main() => runApp(const SafeLensAvatarApp());

class SafeLensAvatarApp extends StatelessWidget {
  const SafeLensAvatarApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SafeLens', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, scaffoldBackgroundColor: const Color(0xFFF7F3E8),
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4F8F89),
        primary: const Color(0xFF4F8F89), secondary: const Color(0xFFA8C3A0), surface: const Color(0xFFF7F3E8)),
      fontFamily: 'Roboto'),
    home: const HomeScreen(),
  );
}
