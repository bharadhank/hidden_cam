import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../models/check_execution_result.dart';
import '../models/scan_method.dart';
import '../models/scan_result_model.dart';
import 'hardware_scanner_channel.dart';
import 'scan_evaluator.dart';
import 'storage_service.dart';

class ScanTelemetry {
  final int progress;
  final String statusText;
  final String rfStatus;
  final String lensStatus;
  final String magneticStatus;
  final int bleCount;
  final double? signalDbm;
  final double? currentMagneticUt;
  final double? baselineMagneticUt;
  final double? deltaMagneticUt;
  final double? peakMagneticUt;
  final List<double> magneticHistoryUt;
  final List<DiscoveredDeviceInfo> discoveredDevices;
  final int opticalFrames;
  final int opticalPeakLuma;
  final double opticalAmbientLuma;
  final int opticalHotspots;
  final String? opticalAssistHint;

  const ScanTelemetry({
    required this.progress,
    required this.statusText,
    required this.rfStatus,
    required this.lensStatus,
    required this.magneticStatus,
    required this.bleCount,
    this.signalDbm,
    this.currentMagneticUt,
    this.baselineMagneticUt,
    this.deltaMagneticUt,
    this.peakMagneticUt,
    this.magneticHistoryUt = const [],
    this.discoveredDevices = const [],
    this.opticalFrames = 0,
    this.opticalPeakLuma = 0,
    this.opticalAmbientLuma = 0,
    this.opticalHotspots = 0,
    this.opticalAssistHint,
  });

  ScanTelemetry copyWith({
    int? progress,
    String? statusText,
    String? rfStatus,
    String? lensStatus,
    String? magneticStatus,
    int? bleCount,
    double? signalDbm,
    double? currentMagneticUt,
    double? baselineMagneticUt,
    double? deltaMagneticUt,
    double? peakMagneticUt,
    List<double>? magneticHistoryUt,
    List<DiscoveredDeviceInfo>? discoveredDevices,
    int? opticalFrames,
    int? opticalPeakLuma,
    double? opticalAmbientLuma,
    int? opticalHotspots,
    String? opticalAssistHint,
  }) {
    return ScanTelemetry(
      progress: progress ?? this.progress,
      statusText: statusText ?? this.statusText,
      rfStatus: rfStatus ?? this.rfStatus,
      lensStatus: lensStatus ?? this.lensStatus,
      magneticStatus: magneticStatus ?? this.magneticStatus,
      bleCount: bleCount ?? this.bleCount,
      signalDbm: signalDbm ?? this.signalDbm,
      currentMagneticUt: currentMagneticUt ?? this.currentMagneticUt,
      baselineMagneticUt: baselineMagneticUt ?? this.baselineMagneticUt,
      deltaMagneticUt: deltaMagneticUt ?? this.deltaMagneticUt,
      peakMagneticUt: peakMagneticUt ?? this.peakMagneticUt,
      magneticHistoryUt: magneticHistoryUt ?? this.magneticHistoryUt,
      discoveredDevices: discoveredDevices ?? this.discoveredDevices,
      opticalFrames: opticalFrames ?? this.opticalFrames,
      opticalPeakLuma: opticalPeakLuma ?? this.opticalPeakLuma,
      opticalAmbientLuma: opticalAmbientLuma ?? this.opticalAmbientLuma,
      opticalHotspots: opticalHotspots ?? this.opticalHotspots,
      opticalAssistHint: opticalAssistHint ?? this.opticalAssistHint,
    );
  }
}

class ScanService extends ChangeNotifier {
  static final ScanService _instance = ScanService._internal();
  factory ScanService() => _instance;
  ScanService._internal();

  bool _isScanning = false;
  bool _cancelled = false;
  int _scanSessionId = 0;
  ScanMethod _selectedMethod = ScanMethod.availableMethods.first;
  ScanResultModel? _lastResult;
  StreamSubscription<MagnetometerEvent>? _magSub;

  ScanTelemetry _telemetry = const ScanTelemetry(
    progress: 0,
    statusText: 'Initializing hardware checks...',
    rfStatus: 'Standby',
    lensStatus: 'Standby',
    magneticStatus: 'Standby',
    bleCount: 0,
  );

  int get progress => _telemetry.progress;
  bool get isScanning => _isScanning;
  ScanMethod get selectedMethod => _selectedMethod;
  ScanResultModel? get lastResult => _lastResult;
  ScanTelemetry get currentTelemetry => _telemetry;

  void selectMethod(ScanMethod method) {
    _selectedMethod = method;
    notifyListeners();
  }

  void updateTelemetry({
    int? progress,
    String? statusText,
    String? rfStatus,
    String? lensStatus,
    String? magneticStatus,
    int? bleCount,
    double? signalDbm,
    double? currentMagneticUt,
    double? baselineMagneticUt,
    double? deltaMagneticUt,
    double? peakMagneticUt,
    List<double>? magneticHistoryUt,
    List<DiscoveredDeviceInfo>? discoveredDevices,
    int? opticalFrames,
    int? opticalPeakLuma,
    double? opticalAmbientLuma,
    int? opticalHotspots,
    String? opticalAssistHint,
  }) {
    _telemetry = _telemetry.copyWith(
      progress: progress,
      statusText: statusText,
      rfStatus: rfStatus,
      lensStatus: lensStatus,
      magneticStatus: magneticStatus,
      bleCount: bleCount,
      signalDbm: signalDbm,
      currentMagneticUt: currentMagneticUt,
      baselineMagneticUt: baselineMagneticUt,
      deltaMagneticUt: deltaMagneticUt,
      peakMagneticUt: peakMagneticUt,
      magneticHistoryUt: magneticHistoryUt,
      discoveredDevices: discoveredDevices,
      opticalFrames: opticalFrames,
      opticalPeakLuma: opticalPeakLuma,
      opticalAmbientLuma: opticalAmbientLuma,
      opticalHotspots: opticalHotspots,
      opticalAssistHint: opticalAssistHint,
    );
    notifyListeners();
  }

  void resetTelemetry() {
    _scanSessionId++;
    _cancelled = false;
    _isScanning = true;
    _magSub?.cancel();
    _magSub = null;
    _telemetry = const ScanTelemetry(
      progress: 0,
      statusText: 'Preparing requested checks...',
      rfStatus: 'Pending',
      lensStatus: 'Pending',
      magneticStatus: 'Pending',
      bleCount: 0,
    );
    notifyListeners();
  }

  void stopScan() {
    _scanSessionId++;
    _cancelled = true;
    _isScanning = false;
    _magSub?.cancel();
    _magSub = null;
    notifyListeners();
  }

  /// Evaluates Camera + Flashlight or Infrared (IR) visual inspection results.
  CheckExecutionResult buildVisualCameraCheckResult({
    required bool isInfrared,
    required bool permissionGranted,
    required bool permissionPermanentlyDenied,
    required bool cameraAvailable,
    required bool flashAvailable,
    required bool? userSpottedIndicator,
    Map<String, String>? measuredReadings,
    String? errorMessage,
  }) {
    final String checkId = isInfrared ? 'infrared' : 'camera_flashlight';
    final String title =
        isInfrared ? 'Infrared (IR) Check' : 'Camera + Flashlight Check';
    final String limitation = isInfrared
        ? 'Many modern rear phone cameras filter out infrared light. Absence of a glow does not guarantee no IR emitter is present.'
        : 'Light reflections alone do not confirm a hidden camera; glossy plastics, screws, and glass also reflect flashlight beams.';

    if (!permissionGranted) {
      return CheckExecutionResult(
        checkId: checkId,
        title: title,
        status: CheckExecutionStatus.permissionDenied,
        summary: permissionPermanentlyDenied
            ? 'Camera permission is permanently denied in device settings.'
            : 'Camera permission was denied by the user.',
        limitationNote: limitation,
      );
    }

    if (!cameraAvailable) {
      return CheckExecutionResult(
        checkId: checkId,
        title: title,
        status: CheckExecutionStatus.unavailable,
        summary: errorMessage ?? 'No usable camera hardware detected on this device.',
        limitationNote: limitation,
      );
    }

    final mergedReadings = <String, String>{
      'flashAvailable': flashAvailable ? 'Yes' : 'No',
      'band': isInfrared ? 'Near-IR Visual' : 'Optical Reflection',
      ...?measuredReadings,
    };

    if (userSpottedIndicator == null) {
      return CheckExecutionResult(
        checkId: checkId,
        title: title,
        status: CheckExecutionStatus.skipped,
        summary: errorMessage ?? 'Visual camera inspection was not completed.',
        limitationNote: limitation,
        readings: mergedReadings,
      );
    }

    final String? framesStr = mergedReadings['framesAnalyzed'];
    final String frameSuffix =
        framesStr != null && framesStr != '0'
            ? ' ($framesStr live frames analyzed; peak luma ${mergedReadings['peakLuma'] ?? '-'}/255)'
            : '';

    if (userSpottedIndicator) {
      return CheckExecutionResult(
        checkId: checkId,
        title: title,
        status: CheckExecutionStatus.indicatorNoted,
        summary: isInfrared
            ? 'User observed a pulsing or unusual light point via camera preview$frameSuffix.'
            : 'User observed a concentrated lens-like reflection during flashlight sweep$frameSuffix.',
        limitationNote: limitation,
        readings: mergedReadings,
      );
    }

    final flashNote = !isInfrared && !flashAvailable
        ? ' (flashlight unavailable on device; preview-only sweep)'
        : '';

    return CheckExecutionResult(
      checkId: checkId,
      title: title,
      status: CheckExecutionStatus.completedNormal,
      summary: isInfrared
          ? 'Camera-based IR visual check completed with no pulsing IR light spotted$frameSuffix.'
          : 'Camera visual sweep completed$flashNote; no suspicious lens reflection noted$frameSuffix.',
      limitationNote: limitation,
      readings: mergedReadings,
    );
  }

  /// Runs real magnetometer sampling (~5s) using `sensors_plus`.
  Future<CheckExecutionResult> runMagneticSensorCheck({
    Duration sampleDuration = const Duration(seconds: 5),
    Stream<MagnetometerEvent>? customStream,
    int progressStart = 0,
    int progressEnd = 100,
  }) async {
    final int sessionId = _scanSessionId;
    const title = 'Magnetic Sensor Check';
    const limitation =
        'Magnetometer readings reflect local magnetic fields only. Speakers, door latches, magnets, power adapters, and metal frames cause changes and are NOT proof of a camera.';

    if (customStream == null && HardwareScannerChannel.isAndroidPlatform) {
      final caps = await HardwareScannerChannel.getSensorCapabilities();
      if (caps['hasMagnetometer'] != true) {
        updateTelemetry(
          progress: progressEnd,
          magneticStatus: 'Unavailable',
          statusText: 'Magnetometer hardware is not available on this device.',
        );
        return const CheckExecutionResult(
          checkId: 'magnetic',
          title: title,
          status: CheckExecutionStatus.unavailable,
          summary: 'No magnetometer sensor found on this device.',
          limitationNote: limitation,
        );
      }
    }

    if (customStream == null && !kIsWeb && !Platform.isAndroid && !Platform.isIOS) {
      updateTelemetry(
        progress: progressEnd,
        magneticStatus: 'Unsupported on desktop',
        statusText: 'Magnetometer sensor is unavailable on desktop.',
      );
      return const CheckExecutionResult(
        checkId: 'magnetic',
        title: title,
        status: CheckExecutionStatus.unavailable,
        summary: 'Magnetometer sensor is not available on this platform.',
        limitationNote: limitation,
      );
    }

    final completer = Completer<CheckExecutionResult>();
    final List<double> samples = [];
    final List<double> baselineWindow = [];
    final List<double> historyWindow = [];
    double? baselineUt;
    double maxDeltaUt = 0.0;
    double peakUt = 0.0;
    double minUt = double.infinity;
    int sustainedHighCount = 0;
    final DateTime startedAt = DateTime.now();

    Timer? completionTimer;
    Timer? firstSampleTimeout;

    void finishCheck() {
      completionTimer?.cancel();
      firstSampleTimeout?.cancel();
      _magSub?.cancel();
      _magSub = null;
      if (completer.isCompleted) return;

      if (_cancelled || sessionId != _scanSessionId) {
        completer.complete(
          const CheckExecutionResult(
            checkId: 'magnetic',
            title: title,
            status: CheckExecutionStatus.skipped,
            summary: 'Magnetic check stopped before completion.',
            limitationNote: limitation,
          ),
        );
        return;
      }

      final double? resolvedBaseline = baselineUt;
      if (samples.isEmpty || resolvedBaseline == null) {
        updateTelemetry(
          progress: progressEnd,
          magneticStatus: 'No sensor data',
          statusText: 'Magnetometer did not report any readings.',
        );
        completer.complete(
          const CheckExecutionResult(
            checkId: 'magnetic',
            title: title,
            status: CheckExecutionStatus.unavailable,
            summary: 'Magnetometer unavailable or timed out without readings.',
            limitationNote: limitation,
          ),
        );
        return;
      }

      // Sustained variation >= 32 µT above calibrated baseline warrants a closer look
      final bool isSignificantVariation =
          sustainedHighCount >= 3 && maxDeltaUt >= 32.0;

      final double avgUt = samples.reduce((a, b) => a + b) / samples.length;
      final readings = <String, String>{
        'baselineUt': '${resolvedBaseline.toStringAsFixed(1)} µT',
        'minUt': '${minUt.toStringAsFixed(1)} µT',
        'avgUt': '${avgUt.toStringAsFixed(1)} µT',
        'peakUt': '${peakUt.toStringAsFixed(1)} µT',
        'peakDeltaUt': '${maxDeltaUt.toStringAsFixed(1)} µT',
        'samples': '${samples.length}',
        'band': 'Magnetometer (µT)',
      };

      updateTelemetry(
        progress: progressEnd,
        magneticStatus:
            '${samples.last.toStringAsFixed(1)} µT (Δ ${maxDeltaUt.toStringAsFixed(1)} µT)',
        deltaMagneticUt: maxDeltaUt,
        peakMagneticUt: peakUt,
        magneticHistoryUt: List.unmodifiable(historyWindow),
      );

      if (isSignificantVariation) {
        completer.complete(
          CheckExecutionResult(
            checkId: 'magnetic',
            title: title,
            status: CheckExecutionStatus.indicatorNoted,
            summary:
                'Sustained magnetic shift observed: baseline ${resolvedBaseline.toStringAsFixed(1)} µT, peak ${peakUt.toStringAsFixed(1)} µT (Δ ${maxDeltaUt.toStringAsFixed(1)} µT).',
            limitationNote: limitation,
            readings: readings,
          ),
        );
      } else {
        completer.complete(
          CheckExecutionResult(
            checkId: 'magnetic',
            title: title,
            status: CheckExecutionStatus.completedNormal,
            summary:
                'Baseline ${resolvedBaseline.toStringAsFixed(1)} µT · Peak ${peakUt.toStringAsFixed(1)} µT (Δ ${maxDeltaUt.toStringAsFixed(1)} µT across ${samples.length} samples).',
            limitationNote: limitation,
            readings: readings,
          ),
        );
      }
    }

    try {
      final stream = customStream ??
          magnetometerEventStream(
            samplingPeriod: const Duration(milliseconds: 100),
          );

      firstSampleTimeout = Timer(const Duration(seconds: 3), () {
        if (samples.isEmpty) {
          finishCheck();
        }
      });

      completionTimer = Timer(sampleDuration, finishCheck);

      _magSub = stream.listen(
        (event) {
          if (_cancelled || sessionId != _scanSessionId) {
            finishCheck();
            return;
          }
          final magnitude = math.sqrt(
            (event.x * event.x) + (event.y * event.y) + (event.z * event.z),
          );
          samples.add(magnitude);
          historyWindow.add(magnitude);
          if (historyWindow.length > 36) {
            historyWindow.removeAt(0);
          }
          if (magnitude > peakUt) peakUt = magnitude;
          if (magnitude < minUt) minUt = magnitude;

          final elapsedMs =
              DateTime.now().difference(startedAt).inMilliseconds;

          if (baselineUt == null) {
            baselineWindow.add(magnitude);
            if (baselineWindow.length >= 6 || elapsedMs >= 1200) {
              baselineUt = baselineWindow.reduce((a, b) => a + b) /
                  baselineWindow.length;
            }
          } else {
            final delta = (magnitude - baselineUt!).abs();
            if (delta > maxDeltaUt) maxDeltaUt = delta;
            if (delta >= 32.0) {
              sustainedHighCount++;
            }
          }

          final fraction = (elapsedMs / sampleDuration.inMilliseconds)
              .clamp(0.0, 1.0);
          final mappedProgress =
              progressStart + ((progressEnd - progressStart) * fraction).round();

          updateTelemetry(
            progress: mappedProgress,
            statusText: baselineUt == null
                ? 'Calibrating ambient magnetic baseline...'
                : 'Sampling magnetometer (${magnitude.toStringAsFixed(1)} µT)...',
            magneticStatus: baselineUt == null
                ? '${magnitude.toStringAsFixed(1)} µT (calibrating)'
                : '${magnitude.toStringAsFixed(1)} µT (Δ ${(magnitude - baselineUt!).abs().toStringAsFixed(1)} µT)',
            currentMagneticUt: magnitude,
            baselineMagneticUt: baselineUt,
            deltaMagneticUt:
                baselineUt == null ? 0.0 : (magnitude - baselineUt!).abs(),
            peakMagneticUt: peakUt,
            magneticHistoryUt: List.unmodifiable(historyWindow),
          );
        },
        onError: (Object err) {
          completionTimer?.cancel();
          firstSampleTimeout?.cancel();
          if (!completer.isCompleted) {
            updateTelemetry(
              progress: progressEnd,
              magneticStatus: 'Sensor error',
            );
            completer.complete(
              CheckExecutionResult(
                checkId: 'magnetic',
                title: title,
                status: CheckExecutionStatus.unavailable,
                summary: 'Magnetometer stream error: $err',
                limitationNote: limitation,
              ),
            );
          }
        },
        cancelOnError: true,
      );
    } catch (e) {
      completionTimer?.cancel();
      firstSampleTimeout?.cancel();
      updateTelemetry(
        progress: progressEnd,
        magneticStatus: 'Unavailable',
      );
      return CheckExecutionResult(
        checkId: 'magnetic',
        title: title,
        status: CheckExecutionStatus.unavailable,
        summary: 'Unable to access magnetometer: $e',
        limitationNote: limitation,
      );
    }

    return completer.future;
  }

  /// Runs real Wi-Fi local network discovery and Bluetooth BLE scan on Android.
  Future<CheckExecutionResult> runWifiBluetoothCheck({
    int progressStart = 0,
    int progressEnd = 100,
  }) async {
    final int sessionId = _scanSessionId;
    const title = 'Wi-Fi + Bluetooth Check';
    const limitation =
        'Ordinary routers, smart TVs, speakers, and phones appear on local Wi-Fi and Bluetooth. Presence of a device is never proof of a hidden camera, and offline SD-card cameras will not appear here.';

    if (!HardwareScannerChannel.isAndroidPlatform) {
      updateTelemetry(
        progress: progressEnd,
        rfStatus: 'Android required',
        statusText: 'Wi-Fi and BLE discovery require an Android device.',
      );
      return const CheckExecutionResult(
        checkId: 'wifi_bluetooth',
        title: title,
        status: CheckExecutionStatus.unavailable,
        summary:
            'Wi-Fi local network and BLE discovery are unavailable on this platform.',
        limitationNote: limitation,
      );
    }

    updateTelemetry(
      progress: progressStart + ((progressEnd - progressStart) * 0.15).round(),
      statusText: 'Checking Wi-Fi & Bluetooth permissions...',
      rfStatus: 'Requesting permissions',
    );

    bool locationGranted = false;
    bool nearbyWifiGranted = false;
    bool btScanGranted = false;

    try {
      final statuses = await [
        Permission.locationWhenInUse,
        Permission.nearbyWifiDevices,
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
      ].request();

      locationGranted =
          statuses[Permission.locationWhenInUse]?.isGranted ?? false;
      nearbyWifiGranted =
          statuses[Permission.nearbyWifiDevices]?.isGranted ?? false;
      btScanGranted = statuses[Permission.bluetoothScan]?.isGranted ?? false;
    } catch (_) {
      // Fallback gracefully if permission handler isn't bound (e.g. tests)
    }

    if (_cancelled || sessionId != _scanSessionId) {
      return const CheckExecutionResult(
        checkId: 'wifi_bluetooth',
        title: title,
        status: CheckExecutionStatus.skipped,
        summary: 'Wi-Fi + Bluetooth check stopped before completion.',
        limitationNote: limitation,
      );
    }

    // 1. Local Wi-Fi + mDNS + subnet scan
    updateTelemetry(
      progress: progressStart + ((progressEnd - progressStart) * 0.35).round(),
      statusText: 'Inspecting connected Wi-Fi & local network services...',
      rfStatus: 'Scanning LAN...',
    );

    final wifiRes = await HardwareScannerChannel.scanLocalNetwork();
    final String wifiStatus = (wifiRes['status'] ?? 'failed').toString();
    final List<DiscoveredDeviceInfo> allDevices = [];

    if (wifiRes['devices'] is List) {
      for (final raw in (wifiRes['devices'] as List)) {
        if (raw is Map) {
          allDevices.add(
            DiscoveredDeviceInfo.fromMap(Map<String, dynamic>.from(raw)),
          );
        }
      }
    }

    if (_cancelled || sessionId != _scanSessionId) {
      return const CheckExecutionResult(
        checkId: 'wifi_bluetooth',
        title: title,
        status: CheckExecutionStatus.skipped,
        summary: 'Wi-Fi + Bluetooth check stopped before completion.',
        limitationNote: limitation,
      );
    }

    // 2. BLE scan
    updateTelemetry(
      progress: progressStart + ((progressEnd - progressStart) * 0.70).round(),
      statusText: 'Scanning nearby Bluetooth Low Energy advertisements...',
      rfStatus: wifiStatus == 'ok'
          ? '${wifiRes['bandLabel'] ?? 'Wi-Fi'} (${wifiRes['deviceCount'] ?? 0} hosts)'
          : _friendlyNetworkStatus(wifiStatus),
      discoveredDevices: List.unmodifiable(allDevices),
    );

    final btRes = await HardwareScannerChannel.scanBluetoothDevices();
    if (_cancelled || sessionId != _scanSessionId) {
      return const CheckExecutionResult(
        checkId: 'wifi_bluetooth',
        title: title,
        status: CheckExecutionStatus.skipped,
        summary: 'Wi-Fi + Bluetooth check stopped before completion.',
        limitationNote: limitation,
      );
    }
    final String btStatus = (btRes['status'] ?? 'failed').toString();
    int bleFoundCount = 0;
    double? strongestRssi;

    if (btRes['devices'] is List) {
      for (final raw in (btRes['devices'] as List)) {
        if (raw is Map) {
          final m = Map<String, dynamic>.from(raw);
          final rssiVal = (m['rssi'] as num?)?.toDouble();
          if (rssiVal != null &&
              (strongestRssi == null || rssiVal > strongestRssi)) {
            strongestRssi = rssiVal;
          }
          allDevices.add(
            DiscoveredDeviceInfo(
              name: (m['name'] ?? 'Nearby BLE Device').toString(),
              address: (m['address'] ?? '').toString(),
              category: (m['category'] ?? 'BLE Beacon').toString(),
              signalInfo: rssiVal != null ? '${rssiVal.toInt()} dBm' : null,
            ),
          );
          bleFoundCount++;
        }
      }
    }

    final bool wifiSucceeded = wifiStatus == 'ok';
    final bool btSucceeded = btStatus == 'ok';

    updateTelemetry(
      progress: progressEnd,
      rfStatus: wifiSucceeded
          ? '${wifiRes['bandLabel'] ?? 'Wi-Fi'} · ${wifiRes['deviceCount'] ?? 0} LAN'
          : _friendlyNetworkStatus(wifiStatus),
      bleCount: bleFoundCount,
      signalDbm: strongestRssi,
      discoveredDevices: List.unmodifiable(allDevices),
    );

    if (!wifiSucceeded && !btSucceeded) {
      final bool wasPermissionDenied = btStatus == 'permission_denied' ||
          (!btScanGranted && !locationGranted && !nearbyWifiGranted);
      return CheckExecutionResult(
        checkId: 'wifi_bluetooth',
        title: title,
        status: wasPermissionDenied
            ? CheckExecutionStatus.permissionDenied
            : CheckExecutionStatus.unavailable,
        summary:
            'Wi-Fi: ${wifiRes['message'] ?? wifiStatus} | Bluetooth: ${btRes['message'] ?? btStatus}',
        limitationNote: limitation,
      );
    }

    // A technically completed scan with zero observations is NOT evidence that
    // the room/network is clear. Keep this check incomplete so the final result
    // becomes Unable to Confirm rather than a reassuring Normal result.
    if (wifiSucceeded && btSucceeded && allDevices.isEmpty) {
      return CheckExecutionResult(
        checkId: 'wifi_bluetooth',
        title: title,
        status: CheckExecutionStatus.unavailable,
        summary: 'No LAN hosts/services or BLE advertisements were observed. '
            'This does not rule out hidden cameras; client isolation, firewalls, '
            'non-advertising devices, and devices on another network can produce zero results. '
            'Wi-Fi: ${wifiRes['message'] ?? 'scan completed'} '
            'Bluetooth: ${btRes['message'] ?? 'scan completed'}',
        limitationNote: limitation,
        readings: <String, String>{
          'wifiStatus': wifiStatus,
          'localIp': (wifiRes['localIp'] ?? 'Unavailable').toString(),
          'bleStatus': btStatus,
          'bleCount': '$bleFoundCount',
        },
      );
    }

    final streamingServices =
        allDevices.where((d) => d.isStreamingService).toList();

    final String wifiPart = wifiSucceeded
        ? 'Wi-Fi (${wifiRes['bandLabel']}): ${wifiRes['deviceCount'] ?? 0} local host/service(s)'
        : 'Wi-Fi: ${wifiRes['message'] ?? _friendlyNetworkStatus(wifiStatus)}';

    final String btPart = btSucceeded
        ? 'BLE: $bleFoundCount nearby beacon(s)'
        : 'BLE: ${btRes['message'] ?? _friendlyNetworkStatus(btStatus)}';

    final readings = <String, String>{
      'wifiStatus': wifiSucceeded ? 'Connected (${wifiRes['bandLabel']})' : wifiStatus,
      'localIp': (wifiRes['localIp'] ?? 'Unavailable').toString(),
      'bleCount': '$bleFoundCount',
      if (strongestRssi != null) 'strongestRssi': '${strongestRssi.toInt()} dBm',
      'band': (wifiRes['bandLabel'] ?? 'Wi-Fi / BLE').toString(),
    };

    if (streamingServices.isNotEmpty) {
      return CheckExecutionResult(
        checkId: 'wifi_bluetooth',
        title: title,
        status: CheckExecutionStatus.indicatorNoted,
        summary:
            'Local RTSP streaming service discovered (${streamingServices.first.name}). $wifiPart · $btPart',
        limitationNote:
            '$limitation Note: Smart doorbells, baby monitors, and media servers also advertise RTSP.',
        readings: readings,
        discoveredDevices: allDevices,
      );
    }

    return CheckExecutionResult(
      checkId: 'wifi_bluetooth',
      title: title,
      status: CheckExecutionStatus.completedNormal,
      summary: '$wifiPart · $btPart',
      limitationNote: limitation,
      readings: readings,
      discoveredDevices: allDevices,
    );
  }

  String _friendlyNetworkStatus(String raw) {
    switch (raw) {
      case 'wifi_disabled':
        return 'Wi-Fi Off';
      case 'wifi_disconnected':
        return 'No Wi-Fi';
      case 'bluetooth_disabled':
        return 'Bluetooth Off';
      case 'permission_denied':
        return 'Permission Denied';
      case 'unsupported':
        return 'Unsupported';
      default:
        return 'Unavailable';
    }
  }

  ScanResultModel finalizeAndSave({
    required ScanMethod method,
    required List<CheckExecutionResult> checkResults,
    String location = 'Inspected Space',
    bool timedOut = false,
    bool stoppedEarly = false,
  }) {
    _isScanning = false;
    final cleanLocation =
        location.trim().isEmpty ? 'Inspected Space' : location.trim();
    final result = ScanEvaluator.evaluate(
      method: method,
      checkResults: checkResults,
      location: cleanLocation,
      timedOut: timedOut,
      stoppedEarly: stoppedEarly,
    );
    _lastResult = result;
    final storage = StorageService();
    if (storage.autoSaveHistory) {
      storage.saveScanResult(result);
    }
    if (storage.isAudioCuesEnabled) {
      SystemSound.play(SystemSoundType.click);
    }
    if (storage.isHapticEnabled) {
      HapticFeedback.lightImpact();
    }
    notifyListeners();
    return result;
  }
}
