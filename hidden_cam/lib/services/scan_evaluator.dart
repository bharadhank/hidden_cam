import '../models/check_execution_result.dart';
import '../models/scan_method.dart';
import '../models/scan_result_model.dart';

class ScanEvaluator {
  static ScanResultModel evaluate({
    required ScanMethod method,
    required List<CheckExecutionResult> checkResults,
    String location = 'Inspected Space',
    bool timedOut = false,
    bool stoppedEarly = false,
  }) {
    final now = DateTime.now();
    final id = 'SL-${(now.millisecondsSinceEpoch % 9000) + 1000}';

    final completedChecks =
        checkResults.where((c) => c.status.didComplete).toList();
    final indicatorChecks = checkResults
        .where((c) => c.status == CheckExecutionStatus.indicatorNoted)
        .toList();
    final incompleteChecks =
        checkResults.where((c) => !c.status.didComplete).toList();

    final String checkSummaryLines = checkResults
        .map((c) => '${c.title} [${c.status.label}]: ${c.summary}')
        .join('\n');

    // 1. Any check observed an actual indicator requiring closer inspection
    if (indicatorChecks.isNotEmpty) {
      final primary = indicatorChecks.first;
      final firstFlaggedDevice = indicatorChecks
          .expand((c) => c.discoveredDevices)
          .where((d) => d.isStreamingService)
          .firstOrNull;

      return ScanResultModel(
        id: id,
        timestamp: now,
        type: ScanResultType.possibleIndicator,
        methodTitle: method.title,
        location: location,
        deviceName: firstFlaggedDevice?.name ?? '${primary.title} observation',
        signalDbm: primary.readings['peakDeltaUt'] ??
            primary.readings['strongestRssi'] ??
            firstFlaggedDevice?.signalInfo,
        frequencyBand: primary.readings['band'] ?? primary.title,
        approximateArea: 'Immediate inspection area',
        detailsNotes:
            'Indicator noted — not proof of a hidden camera.\n$checkSummaryLines',
        isDemo: false,
        checkResults: checkResults,
      );
    }

    // 2. Unable to confirm if no checks completed, timed out, or stopped early
    //    before required checks completed.
    final bool insufficientMulti =
        method.type == ScanMethodType.multiSpectrum &&
            (completedChecks.length < 2 ||
                (stoppedEarly && completedChecks.length < 4));

    if (completedChecks.isEmpty ||
        timedOut ||
        insufficientMulti ||
        (stoppedEarly && completedChecks.isEmpty)) {
      final reasonText = stoppedEarly
          ? 'Scan stopped before all checks finished (${completedChecks.length}/${checkResults.length} completed).'
          : incompleteChecks.isNotEmpty
              ? 'Could not complete all checks (${completedChecks.length}/${checkResults.length} completed).'
              : 'Insufficient device readings collected.';

      return ScanResultModel(
        id: id,
        timestamp: now,
        type: ScanResultType.unableToConfirm,
        methodTitle: method.title,
        location: location,
        detailsNotes: '$reasonText\n$checkSummaryLines',
        isDemo: false,
        checkResults: checkResults,
      );
    }

    // 3. Checks completed cleanly with no anomalous readings
    final partialNotice = incompleteChecks.isNotEmpty
        ? ' (${incompleteChecks.length} check(s) unavailable/skipped)'
        : '';

    return ScanResultModel(
      id: id,
      timestamp: now,
      type: ScanResultType.normal,
      methodTitle: method.title,
      location: location,
      detailsNotes:
          'Completed ${completedChecks.length}/${checkResults.length} check(s) with no unusual indicators noted$partialNotice.\n$checkSummaryLines',
      isDemo: false,
      checkResults: checkResults,
    );
  }
}
