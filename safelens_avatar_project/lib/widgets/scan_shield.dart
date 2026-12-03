import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

class ScanShield extends StatelessWidget {
  const ScanShield({super.key, this.scanning = false});
  final bool scanning;
  @override Widget build(BuildContext context) => SizedBox(width: 180, height: 180, child: Stack(alignment: Alignment.center, children: [
    if (scanning) ...[
      Container(width: 170, height: 170, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFA8C3A0), width: 2))).animate(onPlay: (c) => c.repeat()).scale(begin: const Offset(.72,.72), end: const Offset(1.12,1.12), duration: 1600.ms).fadeOut(begin: .65, duration: 1600.ms),
      Container(width: 130, height: 130, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF4F8F89), width: 2))).animate(onPlay: (c) => c.repeat()).scale(begin: const Offset(.8,.8), end: const Offset(1.2,1.2), duration: 1400.ms).fadeOut(begin: .7, duration: 1400.ms),
    ],
    Container(width: 94, height: 108, decoration: BoxDecoration(color: const Color(0xFF4F8F89), borderRadius: BorderRadius.circular(28), boxShadow: const [BoxShadow(color: Color(0x334F8F89), blurRadius: 22, offset: Offset(0,8))]), child: const Icon(Icons.shield_outlined, size: 62, color: Colors.white)),
  ]));
}
