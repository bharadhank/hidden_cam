import 'package:flutter/material.dart';
import '../models/scan_method.dart';
import 'active_scanning_screen.dart';

/// Entry wrapper that forwards directly to the real [ActiveScanningScreen].
class ScanScreen extends StatelessWidget {
  final ScanMethod? method;

  const ScanScreen({super.key, this.method});

  @override
  Widget build(BuildContext context) {
    return ActiveScanningScreen(
      method: method ?? ScanMethod.availableMethods.first,
    );
  }
}
