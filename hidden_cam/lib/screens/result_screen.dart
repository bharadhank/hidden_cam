import 'package:flutter/material.dart';
import '../models/scan_result_model.dart';
import 'normal_result_screen.dart';
import 'possible_indicator_screen.dart';
import 'unable_to_confirm_screen.dart';

/// Routes to the appropriate real result detail screen based on [result.type].
class ResultScreen extends StatelessWidget {
  final ScanResultModel result;

  const ResultScreen({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    switch (result.type) {
      case ScanResultType.normal:
        return NormalResultScreen(result: result);
      case ScanResultType.possibleIndicator:
        return PossibleIndicatorScreen(result: result);
      case ScanResultType.unableToConfirm:
        return UnableToConfirmScreen(result: result);
    }
  }
}
