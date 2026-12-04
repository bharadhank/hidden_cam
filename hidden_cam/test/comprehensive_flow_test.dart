import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hidden_cam/core/theme/app_theme.dart';
import 'package:hidden_cam/models/check_execution_result.dart';
import 'package:hidden_cam/models/scan_method.dart';
import 'package:hidden_cam/models/scan_result_model.dart';
import 'package:hidden_cam/screens/active_scanning_screen.dart';
import 'package:hidden_cam/screens/device_details_screen.dart';
import 'package:hidden_cam/screens/main_navigation_shell.dart';
import 'package:hidden_cam/screens/onboarding_screen.dart';
import 'package:hidden_cam/screens/report_confirmation_screen.dart';
import 'package:hidden_cam/screens/report_screen.dart';
import 'package:hidden_cam/screens/scan_history_screen.dart';
import 'package:hidden_cam/screens/scan_method_selection_screen.dart';
import 'package:hidden_cam/screens/settings_screen.dart';
import 'package:hidden_cam/services/scan_evaluator.dart';
import 'package:hidden_cam/services/scan_service.dart';
import 'package:hidden_cam/services/storage_service.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    home: child,
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService().init(forceReload: true);
  });

  group('Extra Sensor, Visual & Evaluator Reliability Tests', () {
    test('CheckExecutionResult and DiscoveredDeviceInfo round-trip JSON', () {
      const check = CheckExecutionResult(
        checkId: 'wifi_bluetooth',
        title: 'Wi-Fi + Bluetooth Check',
        status: CheckExecutionStatus.indicatorNoted,
        summary: 'Local RTSP stream found.',
        limitationNote: 'Smart TVs also advertise RTSP.',
        readings: {'localIp': '192.168.1.45', 'bleCount': '3'},
        discoveredDevices: [
          DiscoveredDeviceInfo(
            name: 'Hallway Cam Stream',
            address: '192.168.1.88:554',
            category: 'Streaming service (RTSP)',
            signalInfo: '-62 dBm',
            isStreamingService: true,
          ),
        ],
      );

      final result = ScanResultModel(
        id: 'SL-2222',
        timestamp: DateTime(2026, 12, 4, 14, 0),
        type: ScanResultType.possibleIndicator,
        methodTitle: 'Wi-Fi + Bluetooth Check',
        location: 'Hotel Room',
        checkResults: const [check],
      );

      final decoded = ScanResultModel.fromJson(result.toJson());
      expect(decoded.checkResults.length, 1);
      expect(decoded.checkResults.first.readings['localIp'], '192.168.1.45');
      expect(decoded.checkResults.first.discoveredDevices.first.isStreamingService,
          isTrue);
      expect(decoded.checkResults.first.discoveredDevices.first.address,
          '192.168.1.88:554');
    });

    test('ScanService.runMagneticSensorCheck handles normal ambient variation and telemetry history',
        () async {
      final service = ScanService();
      service.resetTelemetry();
      final events = Stream<MagnetometerEvent>.fromIterable([
        for (int i = 0; i < 12; i++)
          MagnetometerEvent(22.0 + (i % 2), 18.0, 34.0, DateTime.now()),
      ]);

      final res = await service.runMagneticSensorCheck(
        sampleDuration: const Duration(milliseconds: 220),
        customStream: events,
      );

      expect(res.status, CheckExecutionStatus.completedNormal);
      expect(res.readings['baselineUt'], isNotNull);
      expect(res.readings['minUt'], isNotNull);
      expect(res.readings['avgUt'], isNotNull);
      expect(res.readings['peakUt'], isNotNull);
      expect(service.currentTelemetry.magneticHistoryUt.length, 12);
    });

    test('ScanService.runMagneticSensorCheck handles stream error cleanly', () async {
      final service = ScanService();
      service.resetTelemetry();
      final controller = StreamController<MagnetometerEvent>();
      final future = service.runMagneticSensorCheck(
        sampleDuration: const Duration(milliseconds: 500),
        customStream: controller.stream,
      );
      controller.addError(Exception('Sensor disconnected'));
      await controller.close();

      final res = await future;
      expect(res.status, CheckExecutionStatus.unavailable);
      expect(res.summary, contains('Magnetometer stream error'));
    });

    test('ScanService.runMagneticSensorCheck cancels cleanly on stopScan', () async {
      final service = ScanService();
      service.resetTelemetry();
      final controller = StreamController<MagnetometerEvent>();
      final future = service.runMagneticSensorCheck(
        sampleDuration: const Duration(seconds: 4),
        customStream: controller.stream,
      );
      controller.add(MagnetometerEvent(20, 20, 35, DateTime.now()));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      service.stopScan();
      controller.add(MagnetometerEvent(21, 20, 35, DateTime.now()));

      final res = await future;
      await controller.close();
      expect(res.status, CheckExecutionStatus.skipped);
    });

    test('buildVisualCameraCheckResult preserves measured optical telemetry', () {
      final service = ScanService();
      final normalNoFlash = service.buildVisualCameraCheckResult(
        isInfrared: false,
        permissionGranted: true,
        permissionPermanentlyDenied: false,
        cameraAvailable: true,
        flashAvailable: false,
        userSpottedIndicator: false,
        measuredReadings: {'framesAnalyzed': '14', 'peakLuma': '180'},
      );
      expect(normalNoFlash.status, CheckExecutionStatus.completedNormal);
      expect(normalNoFlash.summary, contains('preview-only sweep'));
      expect(normalNoFlash.summary, contains('14 live frames analyzed'));
      expect(normalNoFlash.readings['peakLuma'], '180');

      final irSpotted = service.buildVisualCameraCheckResult(
        isInfrared: true,
        permissionGranted: true,
        permissionPermanentlyDenied: false,
        cameraAvailable: true,
        flashAvailable: false,
        userSpottedIndicator: true,
        measuredReadings: {'framesAnalyzed': '9', 'irCandidateFrames': '4'},
      );
      expect(irSpotted.status, CheckExecutionStatus.indicatorNoted);
      expect(irSpotted.readings['irCandidateFrames'], '4');
    });

    test('ScanEvaluator flags stoppedEarly multi-spectrum as unableToConfirm when no indicator found',
        () {
      final res = ScanEvaluator.evaluate(
        method: ScanMethod.availableMethods.first,
        stoppedEarly: true,
        checkResults: const [
          CheckExecutionResult(
            checkId: 'wifi_bluetooth',
            title: 'Wi-Fi + Bluetooth Check',
            status: CheckExecutionStatus.completedNormal,
            summary: 'Clean LAN.',
          ),
          CheckExecutionResult(
            checkId: 'magnetic',
            title: 'Magnetic Sensor Check',
            status: CheckExecutionStatus.completedNormal,
            summary: 'Baseline 44.1 µT.',
          ),
          CheckExecutionResult(
            checkId: 'camera_flashlight',
            title: 'Camera + Flashlight Check',
            status: CheckExecutionStatus.skipped,
            summary: 'Stopped early.',
          ),
        ],
      );

      expect(res.type, ScanResultType.unableToConfirm);
      expect(res.detailsNotes, contains('stopped before all checks finished'));
    });
  });

  group('End-to-End UI Flow & Interaction Tests', () {
    testWidgets('OnboardingScreen advances all 3 steps and marks completed',
        (tester) async {
      await tester.pumpWidget(_wrap(const OnboardingScreen()));
      expect(find.text('Know your space.'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Check with confidence.'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Your privacy matters.'), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);

      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();
      expect(StorageService().hasCompletedOnboarding, isTrue);
      expect(find.byType(MainNavigationShell), findsOneWidget);
    });

    testWidgets('MainNavigationShell switches between Home, History, Settings',
        (tester) async {
      await tester.pumpWidget(_wrap(const MainNavigationShell()));
      expect(find.text('Stay aware.\nStay comfortable.'), findsOneWidget);

      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('Scan History'), findsOneWidget);

      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Settings & Privacy'), findsOneWidget);
    });

    testWidgets(
        'ScanMethodSelectionScreen selects method & room and opens ActiveScanningScreen with dynamic stepper',
        (tester) async {
      await tester.pumpWidget(_wrap(const ScanMethodSelectionScreen()));

      await tester.tap(find.text('Hotel Room'));
      await tester.pump();
      await tester.ensureVisible(find.text('Camera + Flashlight Check'));
      await tester.tap(find.text('Camera + Flashlight Check'));
      await tester.pump();

      await tester.tap(find.text('Start Selected Scan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.byType(ActiveScanningScreen), findsOneWidget);
      expect(find.text('Torch & Lens'), findsOneWidget);
    });

    testWidgets('ReportScreen validates input and saves report cleanly',
        (tester) async {
      await tester.pumpWidget(_wrap(const ReportScreen()));

      // Empty submit should trigger validation snackbar and stay on ReportScreen
      await tester.ensureVisible(find.text('Submit Report'));
      await tester.tap(find.text('Submit Report'));
      await tester.pump();
      expect(find.textContaining('Please enter a location'), findsOneWidget);
      expect(find.byType(ReportConfirmationScreen), findsNothing);

      // Dismiss validation snackbar before submitting valid form
      ScaffoldMessenger.of(
        tester.element(find.byType(ReportScreen)),
      ).removeCurrentSnackBar();
      await tester.pump();

      await tester.enterText(
        find.byType(TextField).first,
        'Suite 402 Mirror',
      );
      await tester.enterText(
        find.byType(TextField).last,
        'Small pinhole reflection near upper frame.',
      );
      await tester.ensureVisible(find.text('Submit Report'));
      await tester.tap(find.text('Submit Report'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.byType(ReportConfirmationScreen), findsOneWidget);
      expect(StorageService().getSavedReports().length, 1);
      expect(
        StorageService().getSavedReports().first.location,
        'Suite 402 Mirror',
      );
    });

    testWidgets('ScanHistoryScreen filters by status & search and deletes record',
        (tester) async {
      await StorageService().saveScanResult(
        ScanResultModel(
          id: 'SL-101',
          timestamp: DateTime(2026, 12, 4, 9, 30),
          type: ScanResultType.normal,
          methodTitle: 'Magnetic Sensor Check',
          location: 'Kitchen',
        ),
      );
      await StorageService().saveScanResult(
        ScanResultModel(
          id: 'SL-102',
          timestamp: DateTime(2026, 12, 4, 10, 15),
          type: ScanResultType.possibleIndicator,
          methodTitle: 'Wi-Fi + Bluetooth Check',
          location: 'Guest Bedroom',
        ),
      );

      await tester.pumpWidget(_wrap(const ScanHistoryScreen()));
      expect(find.textContaining('Guest Bedroom'), findsOneWidget);
      expect(find.textContaining('Kitchen'), findsOneWidget);

      await tester.tap(find.text('Flagged (1)'));
      await tester.pump();
      expect(find.textContaining('Guest Bedroom'), findsOneWidget);
      expect(find.textContaining('Kitchen'), findsNothing);

      await tester.tap(find.text('All Scans (2)'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Kitchen');
      await tester.pump();
      expect(find.textContaining('Kitchen ·'), findsOneWidget);
      expect(find.textContaining('Guest Bedroom'), findsNothing);

      await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
      await tester.pump();
      expect(StorageService().getScanHistory().length, 1);
    });

    testWidgets('SettingsScreen switches persist and clear local data works',
        (tester) async {
      await StorageService().saveScanResult(
        ScanResultModel(
          id: 'SL-300',
          timestamp: DateTime(2026, 12, 4),
          type: ScanResultType.normal,
          methodTitle: 'Magnetic Sensor Check',
          location: 'Office',
        ),
      );

      await tester.pumpWidget(_wrap(const SettingsScreen()));
      final autoSaveSwitch = find.byType(Switch).first;
      await tester.tap(autoSaveSwitch);
      await tester.pumpAndSettle();
      expect(StorageService().autoSaveHistory, isFalse);

      await tester.scrollUntilVisible(
        find.text('Clear Local History & Reports'),
        200,
      );
      await tester.tap(find.text('Clear Local History & Reports'));
      await tester.pumpAndSettle();
      expect(find.text('Clear All Local Data?'), findsOneWidget);

      await tester.tap(find.text('Clear All'));
      await tester.pumpAndSettle();
      expect(StorageService().getScanHistory(), isEmpty);
    });

    testWidgets('DeviceDetailsScreen info button opens explanatory sheet',
        (tester) async {
      final flagged = ScanResultModel(
        id: 'SL-777',
        timestamp: DateTime(2026, 12, 4, 12, 0),
        type: ScanResultType.possibleIndicator,
        methodTitle: 'Camera + Flashlight Check',
        location: 'Wardrobe Mirror',
      );
      await tester.pumpWidget(_wrap(DeviceDetailsScreen(result: flagged)));
      await tester.tap(find.byIcon(Icons.info_outline_rounded).first);
      await tester.pumpAndSettle();

      expect(find.text('About Finding #SL-777'), findsOneWidget);
    });
  });
}
