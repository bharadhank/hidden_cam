import 'package:flutter/material.dart';
import '../widgets/guide_avatar.dart';
import '../widgets/scan_shield.dart';

class ScanScreen extends StatefulWidget { const ScanScreen({super.key}); @override State<ScanScreen> createState() => _ScanScreenState(); }
class _ScanScreenState extends State<ScanScreen> { bool scanning = false; bool finished = false;
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Guided check')), body: SafeArea(child: ListView(padding: const EdgeInsets.all(22), children: [
    const GuideAvatar(mode: AvatarMode.fallback, height: 110), const SizedBox(height: 12),
    Text(finished ? 'Check complete' : scanning ? 'Guided check in progress' : 'Before you begin', style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: Color(0xFF23483F))),
    const SizedBox(height: 8), Text(finished ? 'Nothing suspicious was identified during this check. This does not guarantee that the space is free of hidden cameras.' : 'Use the app’s supported checks carefully. Avoid touching unknown devices or entering restricted areas.', style: const TextStyle(fontSize: 15, height: 1.5)),
    Center(child: ScanShield(scanning: scanning)),
    if (scanning) const LinearProgressIndicator(minHeight: 5), const SizedBox(height: 18),
    FilledButton(onPressed: () => setState(() { if (!scanning && !finished) { scanning = true; } else if (scanning) { scanning = false; finished = true; } else { scanning = false; finished = false; } }), child: Text(finished ? 'Start again' : scanning ? 'Finish demo check' : 'Begin demo check')),
    const SizedBox(height: 8), const Text('Demo screen only: this starter UI does not perform real camera detection.', style: TextStyle(color: Colors.black54, fontSize: 12)),
  ]))); }
}
