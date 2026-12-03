import 'package:flutter/material.dart';
import '../widgets/guide_avatar.dart';
import '../widgets/scan_shield.dart';
import 'scan_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});
  @override Widget build(BuildContext context) => Scaffold(body: SafeArea(child: ListView(padding: const EdgeInsets.all(22), children: [
    const Row(children: [Icon(Icons.shield_moon_outlined, color: Color(0xFF23483F), size: 32), SizedBox(width: 10), Text('SafeLens', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: Color(0xFF23483F)))]),
    const SizedBox(height: 18),
    Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFE8EBDD), borderRadius: BorderRadius.circular(28)), child: const GuideAvatar(mode: AvatarMode.interactive3D, height: 250)),
    const SizedBox(height: 18), const Text('Hi! I’m your SafeLens guide.', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF23483F))),
    const SizedBox(height: 8), const Text('I’ll help you understand possible indicators and practical privacy checks. No scan can guarantee that a hidden camera is absent.', style: TextStyle(fontSize: 15, height: 1.5)),
    const SizedBox(height: 16), const Center(child: ScanShield()),
    FilledButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ScanScreen())), icon: const Icon(Icons.radar), label: const Text('Start a guided check'), style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54))),
    const SizedBox(height: 10), const Text('Privacy-first: scan results are indicators, not proof.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF536B61), fontSize: 12)),
  ])));
}
