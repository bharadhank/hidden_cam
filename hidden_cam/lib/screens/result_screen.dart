import 'package:flutter/material.dart';
import '../models/scan_result_model.dart';
import 'device_details_screen.dart';
import 'normal_result_screen.dart';
import 'possible_indicator_screen.dart';
import 'unable_to_confirm_screen.dart';

/// Shared router for all scan result screens, avoiding duplicated navigation switches.
class ResultScreen extends StatelessWidget {
  final ScanResultModel result;

  const ResultScreen({super.key, required this.result});

  static Widget screenFor(
    ScanResultModel result, {
    bool openDeviceDetailsDirectly = false,
  }) {
    switch (result.type) {
      case ScanResultType.normal:
        return NormalResultScreen(result: result);
      case ScanResultType.possibleIndicator:
        return openDeviceDetailsDirectly
            ? DeviceDetailsScreen(result: result)
            : PossibleIndicatorScreen(result: result);
      case ScanResultType.unableToConfirm:
        return UnableToConfirmScreen(result: result);
    }
  }

  static Future<T?> open<T>(
    BuildContext context,
    ScanResultModel result, {
    bool replace = false,
    bool openDeviceDetailsDirectly = false,
  }) {
    final route = PageRouteBuilder<T>(
      pageBuilder: (ctx, anim, secAnim) => screenFor(
        result,
        openDeviceDetailsDirectly: openDeviceDetailsDirectly,
      ),
      transitionsBuilder: (ctx, anim, secAnim, child) =>
          FadeTransition(opacity: anim, child: child),
      transitionDuration: const Duration(milliseconds: 300),
    );
    return replace
        ? Navigator.pushReplacement(context, route)
        : Navigator.push(context, route);
  }

  @override
  Widget build(BuildContext context) => screenFor(result);
}
