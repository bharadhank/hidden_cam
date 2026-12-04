import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../core/theme/app_colors.dart';
import '../models/check_execution_result.dart';
import '../models/scan_method.dart';
import '../services/hardware_scanner_channel.dart';
import '../services/optical_frame_analyzer.dart';
import '../services/scan_service.dart';
import '../services/storage_service.dart';
import '../widgets/primary_button.dart';
import 'processing_screen.dart';

enum _VisualStage { none, cameraFlashlight, infrared }

class ActiveScanningScreen extends StatefulWidget {
  final ScanMethod method;
  final String locationLabel;

  const ActiveScanningScreen({
    super.key,
    required this.method,
    this.locationLabel = 'Inspected Space',
  });

  @override
  State<ActiveScanningScreen> createState() => _ActiveScanningScreenState();
}

class _ActiveScanningScreenState extends State<ActiveScanningScreen>
    with SingleTickerProviderStateMixin {
  final ScanService _scanService = ScanService();
  late AnimationController _radarSweepController;

  final List<CheckExecutionResult> _collectedResults = [];
  bool _disposed = false;
  bool _finished = false;

  // Camera + Flashlight / IR live state
  _VisualStage _visualStage = _VisualStage.none;
  CameraController? _cameraController;
  List<CameraDescription> _cameras = const [];
  int _selectedCameraIndex = 0;
  bool _torchOn = false;
  bool _hasFlash = false;
  bool _cameraPermissionGranted = false;
  bool _cameraPermanentlyDenied = false;
  bool _cameraInitializing = false;
  String? _cameraError;
  double _minZoom = 1.0;
  double _maxZoom = 1.0;
  double _currentZoom = 1.0;
  bool _glintFilterOn = false;

  final OpticalTemporalTracker _opticalTracker = OpticalTemporalTracker();
  OpticalFrameStats? _latestFrameStats;
  DateTime _lastFrameAnalyzedAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _analyzingFrame = false;

  @override
  void initState() {
    super.initState();
    _radarSweepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
    _scanService.resetTelemetry();
    _beginWorkflow();
  }

  bool get _isFlutterTest =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  Future<void> _beginWorkflow() async {
    if (_isFlutterTest) {
      // Allow widget smoke tests to render safely without platform plugins.
      return;
    }

    try {
      switch (widget.method.type) {
        case ScanMethodType.cameraFlashlight:
          await _enterVisualStage(_VisualStage.cameraFlashlight);
          break;
        case ScanMethodType.infraredCheck:
          await _enterVisualStage(_VisualStage.infrared);
          break;
        case ScanMethodType.magneticSensor:
          _scanService.updateTelemetry(
            progress: 10,
            statusText: 'Starting magnetometer sweep...',
          );
          final magResult = await _scanService.runMagneticSensorCheck(
            progressStart: 10,
            progressEnd: 100,
          );
          _collectedResults.add(magResult);
          _completeWorkflow();
          break;
        case ScanMethodType.wifiBluetooth:
          _scanService.updateTelemetry(
            progress: 10,
            statusText: 'Starting Wi-Fi & Bluetooth check...',
          );
          final netResult = await _scanService.runWifiBluetoothCheck(
            progressStart: 10,
            progressEnd: 100,
          );
          _collectedResults.add(netResult);
          _completeWorkflow();
          break;
        case ScanMethodType.multiSpectrum:
          // Phase 1: Wi-Fi & Bluetooth discovery
          final netResult = await _scanService.runWifiBluetoothCheck(
            progressStart: 5,
            progressEnd: 35,
          );
          if (_disposed || _finished) return;
          _collectedResults.add(netResult);

          // Phase 2: Magnetometer sweep
          final magResult = await _scanService.runMagneticSensorCheck(
            progressStart: 35,
            progressEnd: 65,
          );
          if (_disposed || _finished) return;
          _collectedResults.add(magResult);

          // Phase 3: Guided Camera + Flashlight visual check
          await _enterVisualStage(_VisualStage.cameraFlashlight, progress: 72);
          break;
      }
    } catch (e) {
      if (_disposed || _finished) return;
      _collectedResults.add(
        CheckExecutionResult(
          checkId: 'workflow_error',
          title: widget.method.title,
          status: CheckExecutionStatus.failed,
          summary: 'Scan encountered an unexpected error: $e',
        ),
      );
      _completeWorkflow();
    }
  }

  Future<void> _enterVisualStage(
    _VisualStage stage, {
    int progress = 45,
  }) async {
    if (_disposed || _finished) return;

    await _disposeCamera();
    if (!mounted) return;

    setState(() {
      _visualStage = stage;
      _cameraInitializing = true;
      _cameraError = null;
      _torchOn = false;
      _latestFrameStats = null;
    });
    _opticalTracker.reset();

    _scanService.updateTelemetry(
      progress: progress,
      statusText: stage == _VisualStage.infrared
          ? 'Preparing camera for Infrared (IR) visual inspection...'
          : 'Preparing camera & flashlight for optical reflection check...',
      lensStatus: 'Initializing camera...',
    );

    bool granted = false;
    bool permanentlyDenied = false;

    try {
      if (kIsWeb || Platform.isAndroid || Platform.isIOS) {
        final status = await Permission.camera.request();
        granted = status.isGranted;
        permanentlyDenied = status.isPermanentlyDenied;
      }
    } catch (_) {
      granted = false;
    }

    if (_disposed || _finished || !mounted) return;

    if (!granted) {
      setState(() {
        _cameraPermissionGranted = false;
        _cameraPermanentlyDenied = permanentlyDenied;
        _cameraInitializing = false;
        _cameraError = permanentlyDenied
            ? 'Camera permission is permanently denied. Enable it in App Settings or skip this check.'
            : 'Camera permission was denied. Grant permission to inspect visually or skip.';
      });
      _scanService.updateTelemetry(
        lensStatus: 'Permission Denied',
        statusText: 'Camera permission required for visual inspection.',
      );
      return;
    }

    try {
      final caps = await HardwareScannerChannel.getCameraCapabilities();
      final cameras = await availableCameras();

      if (_disposed || _finished || !mounted) return;

      if (cameras.isEmpty) {
        setState(() {
          _cameraPermissionGranted = true;
          _hasFlash = false;
          _cameraInitializing = false;
          _cameraError = 'No usable camera found on this device.';
        });
        _scanService.updateTelemetry(
          lensStatus: 'No Camera',
          statusText: 'No camera hardware detected.',
        );
        return;
      }

      // Prefer rear camera first for Flashlight check; allow switching in IR check
      int preferredIndex = cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
      );
      if (preferredIndex < 0) preferredIndex = 0;

      _cameras = cameras;
      _selectedCameraIndex = preferredIndex;
      _hasFlash = caps['hasFlash'] == true ||
          cameras[preferredIndex].lensDirection == CameraLensDirection.back;
      _cameraPermissionGranted = true;

      await _startCameraAtIndex(preferredIndex);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cameraPermissionGranted = true;
        _cameraInitializing = false;
        _cameraError = 'Unable to open camera preview: $e';
      });
      _scanService.updateTelemetry(
        lensStatus: 'Camera Unavailable',
        statusText: 'Camera initialization failed.',
      );
    }
  }

  Future<void> _startCameraAtIndex(int index) async {
    await _disposeCamera();
    if (_disposed || _finished || _cameras.isEmpty) return;

    final desc = _cameras[index];
    final controller = CameraController(
      desc,
      ResolutionPreset.medium,
      enableAudio: false,
    );

    try {
      await controller.initialize().timeout(const Duration(seconds: 8));
      if (_disposed || _finished || !mounted) {
        await controller.dispose();
        return;
      }

      bool flashReady = false;
      if (_visualStage == _VisualStage.cameraFlashlight &&
          desc.lensDirection == CameraLensDirection.back) {
        try {
          await controller.setFlashMode(FlashMode.off);
          flashReady = true;
        } catch (_) {
          flashReady = false;
        }
      }

      double minZ = 1.0;
      double maxZ = 1.0;
      try {
        minZ = await controller.getMinZoomLevel();
        maxZ = (await controller.getMaxZoomLevel()).clamp(minZ, 4.0);
      } catch (_) {}

      setState(() {
        _cameraController = controller;
        _selectedCameraIndex = index;
        _hasFlash = flashReady;
        _torchOn = false;
        _minZoom = minZ;
        _maxZoom = maxZ;
        _currentZoom = minZ;
        _cameraInitializing = false;
        _cameraError = null;
      });

      _scanService.updateTelemetry(
        lensStatus: _visualStage == _VisualStage.infrared
            ? 'IR Preview (${desc.lensDirection.name})'
            : (flashReady ? 'Preview + Torch Ready' : 'Preview Ready (No Flash)'),
        statusText: _visualStage == _VisualStage.infrared
            ? 'Aim camera slowly in dim light to check for pulsing IR light.'
            : 'Sweep objects slowly; tap Flashlight to check curved reflections.',
      );

      await _startOpticalStream(controller);
    } catch (e) {
      await controller.dispose();
      if (!mounted) return;
      setState(() {
        _cameraInitializing = false;
        _cameraError = 'Camera preview could not start: $e';
      });
    }
  }

  Future<void> _toggleTorch() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized || !_hasFlash) {
      return;
    }
    final nextState = !_torchOn;
    try {
      await controller.setFlashMode(
        nextState ? FlashMode.torch : FlashMode.off,
      );
      if (!mounted) return;
      setState(() => _torchOn = nextState);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasFlash = false;
        _torchOn = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Flashlight torch is unavailable on this camera.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    final nextIndex = (_selectedCameraIndex + 1) % _cameras.length;
    setState(() => _cameraInitializing = true);
    await _startCameraAtIndex(nextIndex);
  }

  Future<void> _startOpticalStream(CameraController controller) async {
    if (_disposed || _finished || !controller.value.isInitialized) return;
    try {
      if (controller.value.isStreamingImages) return;
      await controller.startImageStream((CameraImage image) {
        if (_disposed || _finished || _analyzingFrame) return;
        final now = DateTime.now();
        if (now.difference(_lastFrameAnalyzedAt).inMilliseconds < 240) {
          return;
        }
        _analyzingFrame = true;
        _lastFrameAnalyzedAt = now;
        try {
          final stats = OpticalFrameAnalyzer.analyzeCameraImage(image);
          if (stats != null && mounted && !_disposed && !_finished) {
            _opticalTracker.recordFrame(stats);
            final bool isIr = _visualStage == _VisualStage.infrared;
            String? assistHint;
            if (isIr) {
              if (stats.isBrightEnvironment) {
                assistHint =
                    'Room is bright — dim lights for clearer near-IR inspection.';
              } else if (stats.hasIrCandidate) {
                assistHint =
                    'Localized bright/violet point detected in reticle — check closely.';
              }
            } else if (stats.hasConcentratedGlint) {
              assistHint =
                  'Concentrated specular reflection in reticle (${stats.hotspotCount} spot) — inspect object up close.';
            }

            setState(() => _latestFrameStats = stats);
            _scanService.updateTelemetry(
              opticalFrames: _opticalTracker.framesAnalyzed,
              opticalPeakLuma: stats.roiPeakLuma,
              opticalAmbientLuma: stats.meanLuma,
              opticalHotspots: stats.hotspotCount,
              opticalAssistHint: assistHint,
            );
          }
        } catch (_) {
          // Skip malformed camera frames silently without interrupting preview.
        } finally {
          _analyzingFrame = false;
        }
      });
    } catch (_) {
      // Some emulators or restricted devices do not support image streams alongside preview.
    }
  }

  Future<void> _recordVisualObservation(bool? spottedIndicator) async {
    if (_disposed || _finished) return;

    final bool isIr = _visualStage == _VisualStage.infrared;
    final result = _scanService.buildVisualCameraCheckResult(
      isInfrared: isIr,
      permissionGranted: _cameraPermissionGranted,
      permissionPermanentlyDenied: _cameraPermanentlyDenied,
      cameraAvailable:
          _cameraController != null && _cameraController!.value.isInitialized,
      flashAvailable: _hasFlash,
      userSpottedIndicator: spottedIndicator,
      measuredReadings: _opticalTracker.toReadingsMap(
        isInfrared: isIr,
        torchOn: _torchOn,
      ),
      errorMessage: _cameraError,
    );
    _collectedResults.add(result);

    if (widget.method.type == ScanMethodType.multiSpectrum &&
        _visualStage == _VisualStage.cameraFlashlight) {
      await _enterVisualStage(_VisualStage.infrared, progress: 88);
      return;
    }

    await _disposeCamera();
    _scanService.updateTelemetry(progress: 100);
    _completeWorkflow();
  }

  Future<void> _disposeCamera() async {
    final controller = _cameraController;
    _cameraController = null;
    if (controller != null) {
      try {
        if (controller.value.isInitialized && controller.value.isStreamingImages) {
          await controller.stopImageStream();
        }
      } catch (_) {}
      try {
        if (controller.value.isInitialized && _torchOn) {
          await controller.setFlashMode(FlashMode.off);
        }
      } catch (_) {}
      try {
        await controller.dispose();
      } catch (_) {}
    }
  }

  void _completeWorkflow({bool timedOut = false, bool stoppedEarly = false}) {
    if (_disposed || _finished || !mounted) return;
    _finished = true;

    final finalResult = _scanService.finalizeAndSave(
      method: widget.method,
      checkResults: List.unmodifiable(_collectedResults),
      location: widget.locationLabel,
      timedOut: timedOut,
      stoppedEarly: stoppedEarly,
    );

    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (ctx, anim, secAnim) => ProcessingScreen(result: finalResult),
        transitionsBuilder: (ctx, anim, secAnim, child) {
          return FadeTransition(opacity: anim, child: child);
        },
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );
  }

  Future<void> _stopScanEarly() async {
    if (_finished) return;
    _scanService.stopScan();
    await _disposeCamera();

    if (_collectedResults.isEmpty) {
      _collectedResults.add(
        CheckExecutionResult(
          checkId: 'cancelled',
          title: widget.method.title,
          status: CheckExecutionStatus.skipped,
          summary: 'Scan was stopped by the user before readings completed.',
        ),
      );
    } else if (widget.method.type == ScanMethodType.multiSpectrum) {
      final existingIds = _collectedResults.map((e) => e.checkId).toSet();
      if (!existingIds.contains('camera_flashlight')) {
        _collectedResults.add(
          const CheckExecutionResult(
            checkId: 'camera_flashlight',
            title: 'Camera + Flashlight Check',
            status: CheckExecutionStatus.skipped,
            summary: 'Stopped before visual flashlight inspection.',
          ),
        );
      }
      if (!existingIds.contains('infrared')) {
        _collectedResults.add(
          const CheckExecutionResult(
            checkId: 'infrared',
            title: 'Infrared (IR) Check',
            status: CheckExecutionStatus.skipped,
            summary: 'Stopped before IR visual inspection.',
          ),
        );
      }
    }

    _completeWorkflow(stoppedEarly: true);
  }

  @override
  void dispose() {
    _disposed = true;
    _radarSweepController.dispose();
    _scanService.stopScan();
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _handleBackNavigation() async {
    _scanService.stopScan();
    await _disposeCamera();
    if (mounted) {
      Navigator.pop(context);
    }
  }

  List<String> _stepperLabels() {
    switch (widget.method.type) {
      case ScanMethodType.multiSpectrum:
        return const ['Wi-Fi/BLE', 'Magnetic', 'Optical', 'IR', 'Summary'];
      case ScanMethodType.cameraFlashlight:
        return const ['Permission', 'Torch & Lens', 'Observe'];
      case ScanMethodType.infraredCheck:
        return const ['Permission', 'IR Preview', 'Observe'];
      case ScanMethodType.magneticSensor:
        return const ['Sensor', 'Baseline', 'Sweep'];
      case ScanMethodType.wifiBluetooth:
        return const ['Permissions', 'Local Wi-Fi', 'BLE Scan'];
    }
  }

  int _activeStepIndex(int progress) {
    switch (widget.method.type) {
      case ScanMethodType.multiSpectrum:
        if (_visualStage == _VisualStage.infrared) return 3;
        if (_visualStage == _VisualStage.cameraFlashlight) return 2;
        if (progress < 35) return 0;
        if (progress < 65) return 1;
        return 4;
      case ScanMethodType.cameraFlashlight:
      case ScanMethodType.infraredCheck:
        if (!_cameraPermissionGranted) return 0;
        return _cameraInitializing ? 0 : 1;
      case ScanMethodType.magneticSensor:
      case ScanMethodType.wifiBluetooth:
        if (progress < 30) return 0;
        if (progress < 70) return 1;
        return 2;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackNavigation();
        }
      },
      child: ListenableBuilder(
        listenable: _scanService,
        builder: (context, _) {
          final telemetry = _scanService.currentTelemetry;
          final stepLabels = _stepperLabels();
          final activePhase = _activeStepIndex(telemetry.progress);

          return Scaffold(
          backgroundColor: AppColors.warmCream,
          appBar: AppBar(
            backgroundColor: AppColors.warmCream,
            elevation: 0,
            scrolledUnderElevation: 0,
            title: const Text(
              'Checking your space',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.deepForestGreen,
                letterSpacing: -0.2,
              ),
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              onPressed: _handleBackNavigation,
            ),
            actions: [
              Container(
                margin: const EdgeInsets.only(right: 4),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(9999),
                  border: Border.all(color: AppColors.outlineLight),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedBuilder(
                      animation: _radarSweepController,
                      builder: (context, _) {
                        final pulse = 0.45 +
                            0.55 *
                                math
                                    .sin(_radarSweepController.value * 2 * math.pi)
                                    .abs();
                        return Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: AppColors.naturalTeal.withValues(alpha: pulse),
                            shape: BoxShape.circle,
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'LIVE',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.naturalTeal,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.info_outline_rounded, size: 22),
                onPressed: _showSensorInfoModal,
              ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Dark-Botanical Scanner / Camera Viewport
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF142E28),
                          AppColors.deepForestGreen,
                          Color(0xFF1C433B),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: const Color(0xFF67D8CD).withValues(alpha: 0.25),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.deepForestGreen.withValues(alpha: 0.22),
                          blurRadius: 24,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        // Method Badge & Step Counter
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.09),
                                  borderRadius: BorderRadius.circular(9999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      widget.method.icon,
                                      size: 14,
                                      color: const Color(0xFF7BE0D6),
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        widget.method.title,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF5EC9BE)
                                    .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(9999),
                                border: Border.all(
                                  color: const Color(0xFF5EC9BE)
                                      .withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                '${telemetry.progress}%',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF9DF2E9),
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        if (_visualStage != _VisualStage.none)
                          _buildVisualInspectionViewport()
                        else
                          _buildRadarViewport(telemetry),

                        const SizedBox(height: 16),

                        // Static Aria Coach & Live Status Strip
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xFF5EC9BE)
                                      .withValues(alpha: 0.16),
                                  border: Border.all(
                                    color: const Color(0xFF7BE0D6),
                                    width: 1.5,
                                  ),
                                ),
                                child: Icon(
                                  _visualStage == _VisualStage.infrared
                                      ? Icons.visibility_outlined
                                      : (_visualStage ==
                                              _VisualStage.cameraFlashlight
                                          ? Icons.flashlight_on_outlined
                                          : Icons.sensors_rounded),
                                  size: 19,
                                  color: const Color(0xFF9DF2E9),
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      telemetry.statusText,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _visualStage == _VisualStage.infrared
                                          ? 'Note: Many rear phone cameras block IR light; absence of a dot is not proof.'
                                          : 'Readings reflect real sensors only — never proof of a hidden camera.',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: Colors.white.withValues(alpha: 0.72),
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Dynamic Method Progress Stepper
                  _PhaseStepperStrip(
                    labels: stepLabels,
                    activePhase: activePhase,
                  ),

                  if (telemetry.magneticHistoryUt.length >= 2) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.outlineLight),
                        boxShadow: [AppColors.softShadow],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Live Magnetometer Waveform',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.deepForestGreen,
                                ),
                              ),
                              Text(
                                'Peak ${telemetry.peakMagneticUt?.toStringAsFixed(1) ?? '-'} µT',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.naturalTeal,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 44,
                            width: double.infinity,
                            child: CustomPaint(
                              painter: _MagneticSparklinePainter(
                                values: telemetry.magneticHistoryUt,
                                baseline: telemetry.baselineMagneticUt,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),

                  // Unified Live Hardware Telemetry Card
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.outlineLight),
                      boxShadow: [AppColors.softShadow],
                    ),
                    child: Column(
                      children: [
                        _TelemetryRow(
                          icon: Icons.explore_outlined,
                          iconBg: AppColors.surfaceContainer,
                          iconColor: AppColors.deepForestGreen,
                          label: 'Magnetometer (µT)',
                          value: telemetry.magneticStatus,
                          badgeText: telemetry.currentMagneticUt != null
                              ? 'Live'
                              : 'Status',
                        ),
                        const Divider(height: 1, color: AppColors.outlineLight),
                        _TelemetryRow(
                          icon: Icons.wifi_tethering_rounded,
                          iconBg: AppColors.tealLight,
                          iconColor: AppColors.naturalTeal,
                          label: 'Wi-Fi & Local Network',
                          value: telemetry.rfStatus,
                          badgeText: telemetry.discoveredDevices.isNotEmpty
                              ? '${telemetry.discoveredDevices.length} found'
                              : 'LAN',
                        ),
                        const Divider(height: 1, color: AppColors.outlineLight),
                        _TelemetryRow(
                          icon: Icons.bluetooth_searching_rounded,
                          iconBg: AppColors.sageLight,
                          iconColor: AppColors.naturalTeal,
                          label: 'Bluetooth BLE & Optics',
                          value: telemetry.signalDbm != null
                              ? '${telemetry.bleCount} BLE (${telemetry.signalDbm!.toInt()} dBm) · ${telemetry.lensStatus}'
                              : '${telemetry.bleCount} BLE · ${telemetry.lensStatus}',
                          badgeText: 'Real',
                        ),
                      ],
                    ),
                  ),

                  if (telemetry.discoveredDevices.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.outlineLight),
                        boxShadow: [AppColors.softShadow],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Discovered Nearby Devices (${telemetry.discoveredDevices.length})',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.deepForestGreen,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ...telemetry.discoveredDevices.take(4).map(
                                (d) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.devices_other_rounded,
                                        size: 14,
                                        color: AppColors.naturalTeal,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          '${d.name} (${d.category})',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.textSecondary,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (d.signalInfo != null)
                                        Text(
                                          d.signalInfo!,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.deepForestGreen,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  // Bottom Stop Scan CTA
                  PrimaryButton(
                    text: 'Stop Scan',
                    icon: Icons.stop_rounded,
                    backgroundColor: AppColors.deepForestGreen,
                    onPressed: _stopScanEarly,
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    'SafeLens processes all checks locally on-device. No video is saved or uploaded.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textTertiary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        },
      ),
    );
  }

  Widget _buildRadarViewport(ScanTelemetry telemetry) {
    return SizedBox(
      width: 220,
      height: 220,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _radarSweepController,
            builder: (context, _) {
              return CustomPaint(
                size: const Size(220, 220),
                painter: _RadarSweepPainter(
                  sweepProgress: _radarSweepController.value,
                  accentColor: const Color(0xFF67D8CD),
                ),
              );
            },
          ),
          CustomPaint(
            size: const Size(220, 220),
            painter: _ScanGaugePainter(
              progress: telemetry.progress / 100.0,
              arcColor: const Color(0xFF5EC9BE),
              trackColor: Colors.white.withValues(alpha: 0.14),
            ),
          ),
          Container(
            width: 132,
            height: 132,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFF2B6055).withValues(alpha: 0.92),
                  const Color(0xFF132D27).withValues(alpha: 0.96),
                ],
              ),
              border: Border.all(
                color: const Color(0xFF67D8CD).withValues(alpha: 0.4),
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.shield_outlined,
                  size: 24,
                  color: Color(0xFF7BE0D6),
                ),
                const SizedBox(height: 4),
                Text(
                  telemetry.currentMagneticUt != null
                      ? '${telemetry.currentMagneticUt!.toStringAsFixed(0)} µT'
                      : '${telemetry.progress}%',
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.05,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 5),
                _SignalBarsIndicator(phase: _radarSweepController),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVisualInspectionViewport() {
    final bool isIr = _visualStage == _VisualStage.infrared;
    final controller = _cameraController;
    final bool hasPreview =
        controller != null && controller.value.isInitialized;

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            height: 290,
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFF0E211D),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFF67D8CD).withValues(alpha: 0.35),
              ),
            ),
            child: _cameraInitializing
                ? const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF67D8CD),
                    ),
                  )
                : hasPreview
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          ColorFiltered(
                            colorFilter: _glintFilterOn
                                ? const ColorFilter.matrix([
                                    1.45, 0.0, 0.0, 0.0, -35.0,
                                    0.0, 1.55, 0.0, 0.0, -25.0,
                                    0.0, 0.0, 1.65, 0.0, -15.0,
                                    0.0, 0.0, 0.0, 1.0, 0.0,
                                  ])
                                : const ColorFilter.mode(
                                    Colors.transparent,
                                    BlendMode.dst,
                                  ),
                            child: FittedBox(
                              fit: BoxFit.cover,
                              clipBehavior: Clip.hardEdge,
                              child: SizedBox(
                                width:
                                    controller.value.previewSize?.height ?? 300,
                                height:
                                    controller.value.previewSize?.width ?? 400,
                                child: CameraPreview(controller),
                              ),
                            ),
                          ),
                          // Subtle optical alignment reticle + real-time hotspot markers
                          Center(
                            child: Container(
                              width: 132,
                              height: 132,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: (_latestFrameStats != null &&
                                          (isIr
                                              ? _latestFrameStats!.hasIrCandidate
                                              : _latestFrameStats!
                                                  .hasConcentratedGlint))
                                      ? AppColors.softAmber
                                      : const Color(0xFF7BE0D6)
                                          .withValues(alpha: 0.78),
                                  width: 1.8,
                                ),
                              ),
                            ),
                          ),
                          if (_latestFrameStats != null &&
                              _latestFrameStats!.hotspots.isNotEmpty)
                            LayoutBuilder(
                              builder: (ctx, box) {
                                return Stack(
                                  children: _latestFrameStats!.hotspots
                                      .take(4)
                                      .map((spot) {
                                    final left =
                                        (spot.nx * box.maxWidth) - 10;
                                    final top =
                                        (spot.ny * box.maxHeight) - 10;
                                    return Positioned(
                                      left: left.clamp(4.0, box.maxWidth - 24),
                                      top: top.clamp(4.0, box.maxHeight - 24),
                                      child: Container(
                                        width: 20,
                                        height: 20,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: AppColors.softAmber,
                                            width: 1.6,
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                );
                              },
                            ),
                          if (_latestFrameStats != null)
                            Positioned(
                              bottom: 10,
                              left: 10,
                              right: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.62),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _scanService
                                          .currentTelemetry.opticalAssistHint ??
                                      'Peak ${_latestFrameStats!.roiPeakLuma}/255 · Ambient ${_latestFrameStats!.meanLuma.toStringAsFixed(0)} · Spots ${_latestFrameStats!.hotspotCount}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          // Torch / High-Contrast Glint Aid / Camera switch controls
                          Positioned(
                            top: 10,
                            right: 10,
                            left: 10,
                            child: Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _OverlayControlButton(
                                  icon: Icons.contrast_rounded,
                                  label: _glintFilterOn
                                      ? 'Contrast On'
                                      : 'Contrast Aid',
                                  active: _glintFilterOn,
                                  onTap: () {
                                    if (StorageService().isHapticEnabled) {
                                      HapticFeedback.selectionClick();
                                    }
                                    setState(
                                      () => _glintFilterOn = !_glintFilterOn,
                                    );
                                  },
                                ),
                                if (!isIr)
                                  _OverlayControlButton(
                                    icon: _torchOn
                                        ? Icons.flash_on_rounded
                                        : Icons.flash_off_rounded,
                                    label: _hasFlash
                                        ? (_torchOn ? 'Torch On' : 'Torch Off')
                                        : 'No Flash',
                                    active: _torchOn,
                                    onTap: _hasFlash ? _toggleTorch : null,
                                  ),
                                if (isIr && _cameras.length > 1)
                                  _OverlayControlButton(
                                    icon: Icons.cameraswitch_rounded,
                                    label: 'Switch Lens',
                                    active: false,
                                    onTap: _switchCamera,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.videocam_off_outlined,
                              size: 36,
                              color: Color(0xFF9DF2E9),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _cameraError ??
                                  'Camera preview unavailable on this device.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Colors.white,
                                height: 1.4,
                              ),
                            ),
                            if (!_cameraPermissionGranted) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                children: [
                                  FilledButton.tonal(
                                    onPressed: _cameraPermanentlyDenied
                                        ? openAppSettings
                                        : () => _enterVisualStage(_visualStage),
                                    child: Text(
                                      _cameraPermanentlyDenied
                                          ? 'Open Settings'
                                          : 'Retry Permission',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
          ),
        ),
        const SizedBox(height: 12),
        if (hasPreview && _maxZoom > _minZoom + 0.1) ...[
          Row(
            children: [
              const Icon(
                Icons.zoom_in_rounded,
                size: 16,
                color: Color(0xFF9DF2E9),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 2.5,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 7,
                    ),
                    activeTrackColor: const Color(0xFF5EC9BE),
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.2),
                    thumbColor: const Color(0xFF9DF2E9),
                  ),
                  child: Slider(
                    value: _currentZoom.clamp(_minZoom, _maxZoom),
                    min: _minZoom,
                    max: _maxZoom,
                    onChanged: (val) async {
                      setState(() => _currentZoom = val);
                      try {
                        await controller.setZoomLevel(val);
                      } catch (_) {}
                    },
                  ),
                ),
              ),
              Text(
                '${_currentZoom.toStringAsFixed(1)}x',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF9DF2E9),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
        if (hasPreview) ...[
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF5EC9BE),
                    foregroundColor: const Color(0xFF102822),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => _recordVisualObservation(false),
                  icon: const Icon(Icons.check_rounded, size: 17),
                  label: Text(
                    isIr ? 'No IR Dot Seen' : 'No Glint Seen',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.softAmber,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => _recordVisualObservation(true),
                  icon: const Icon(Icons.visibility_rounded, size: 17),
                  label: Text(
                    isIr ? 'Spotted Light' : 'Spotted Glint',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => _recordVisualObservation(null),
            child: const Text(
              'Skip / Could not verify visually',
              style: TextStyle(
                fontSize: 11.5,
                color: Color(0xFFA7DCD4),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ] else
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.14),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => _recordVisualObservation(null),
              child: const Text('Continue Without Camera'),
            ),
          ),
      ],
    );
  }

  void _showSensorInfoModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.info_rounded, color: AppColors.naturalTeal),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.method.title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.deepForestGreen,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'What it checks:\n${widget.method.canDetect}',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.deepForestGreen,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Limitations:\n${widget.method.cannotDetect}',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              text: 'Got it',
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverlayControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  const _OverlayControlButton({
    required this.icon,
    required this.label,
    required this.active,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFF5EC9BE)
              : Colors.black.withValues(alpha: 0.58),
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: active ? const Color(0xFF102822) : Colors.white,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: active ? const Color(0xFF102822) : Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TelemetryRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final String badgeText;

  const _TelemetryRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.badgeText,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textTertiary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.deepForestGreen,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(9999),
            ),
            child: Text(
              badgeText,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.naturalTeal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhaseStepperStrip extends StatelessWidget {
  final List<String> labels;
  final int activePhase;

  const _PhaseStepperStrip({
    required this.labels,
    required this.activePhase,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.outlineLight),
        boxShadow: [AppColors.softShadow],
      ),
      child: Row(
        children: List.generate(labels.length, (index) {
          final isDone = index < activePhase;
          final isCurrent = index == activePhase;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDone
                          ? AppColors.naturalTeal
                          : isCurrent
                              ? const Color(0xFF5EC9BE)
                              : AppColors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(9999),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (isDone) ...[
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 11,
                          color: AppColors.naturalTeal,
                        ),
                        const SizedBox(width: 3),
                      ],
                      Flexible(
                        child: Text(
                          labels[index],
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: isCurrent || isDone
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isCurrent || isDone
                                ? AppColors.deepForestGreen
                                : AppColors.textTertiary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _SignalBarsIndicator extends StatelessWidget {
  final Animation<double> phase;

  const _SignalBarsIndicator({required this.phase});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: phase,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(4, (index) {
            final wave =
                math.sin((phase.value * 2 * math.pi) + (index * 1.1)).abs();
            final barHeight = 4.0 + (wave * 7.0);
            return Container(
              width: 2.5,
              height: barHeight,
              margin: const EdgeInsets.symmetric(horizontal: 1.2),
              decoration: BoxDecoration(
                color: const Color(0xFF7BE0D6),
                borderRadius: BorderRadius.circular(99),
              ),
            );
          }),
        );
      },
    );
  }
}

class _MagneticSparklinePainter extends CustomPainter {
  final List<double> values;
  final double? baseline;

  _MagneticSparklinePainter({required this.values, this.baseline});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;

    double minV = values.reduce(math.min);
    double maxV = values.reduce(math.max);
    if (baseline != null) {
      minV = math.min(minV, baseline! - 5);
      maxV = math.max(maxV, baseline! + 5);
    }
    final range = math.max(maxV - minV, 8.0);

    if (baseline != null) {
      final baseY = size.height - (((baseline! - minV) / range) * size.height);
      final basePaint = Paint()
        ..color = AppColors.outlineLight
        ..strokeWidth = 1.0;
      canvas.drawLine(Offset(0, baseY), Offset(size.width, baseY), basePaint);
    }

    final path = Path();
    for (int i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * size.width;
      final norm = ((values[i] - minV) / range).clamp(0.0, 1.0);
      final y = size.height - (norm * (size.height - 6)) - 3;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final linePaint = Paint()
      ..color = AppColors.naturalTeal
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant _MagneticSparklinePainter oldDelegate) {
    return oldDelegate.values != values || oldDelegate.baseline != baseline;
  }
}

class _RadarSweepPainter extends CustomPainter {
  final double sweepProgress;
  final Color accentColor;

  _RadarSweepPainter({
    required this.sweepProgress,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = (size.width / 2) - 18;

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (final factor in [0.45, 0.72, 0.96]) {
      canvas.drawCircle(center, maxRadius * factor, gridPaint);
    }

    canvas.drawLine(
      Offset(center.dx - maxRadius, center.dy),
      Offset(center.dx + maxRadius, center.dy),
      gridPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - maxRadius),
      Offset(center.dx, center.dy + maxRadius),
      gridPaint,
    );

    final sweepAngle = sweepProgress * 2 * math.pi;
    final rect = Rect.fromCircle(center: center, radius: maxRadius);
    final beamPaint = Paint()
      ..shader = SweepGradient(
        startAngle: 0.0,
        endAngle: math.pi / 2.2,
        colors: [
          Colors.transparent,
          accentColor.withValues(alpha: 0.24),
        ],
        transform: GradientRotation(sweepAngle),
      ).createShader(rect);

    canvas.drawCircle(center, maxRadius, beamPaint);
  }

  @override
  bool shouldRepaint(covariant _RadarSweepPainter oldDelegate) {
    return oldDelegate.sweepProgress != sweepProgress;
  }
}

class _ScanGaugePainter extends CustomPainter {
  final double progress;
  final Color arcColor;
  final Color trackColor;

  _ScanGaugePainter({
    required this.progress,
    required this.arcColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 10;

    final groovePaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, groovePaint);

    const int tickCount = 48;
    final tickPaint = Paint()
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < tickCount; i++) {
      final angle = (i * (2 * math.pi / tickCount)) - (math.pi / 2);
      final isPassed = (i / tickCount) <= progress;
      tickPaint.color = isPassed
          ? arcColor.withValues(alpha: 0.75)
          : Colors.white.withValues(alpha: 0.16);

      final rIn = radius - ((i % 4 == 0) ? 9.0 : 5.5);
      final rOut = radius - 3.0;

      canvas.drawLine(
        Offset(
            center.dx + math.cos(angle) * rIn, center.dy + math.sin(angle) * rIn),
        Offset(center.dx + math.cos(angle) * rOut,
            center.dy + math.sin(angle) * rOut),
        tickPaint,
      );
    }

    if (progress <= 0.001) return;

    final sweepAngle = 2 * math.pi * progress;
    final arcRect = Rect.fromCircle(center: center, radius: radius);

    final glowPaint = Paint()
      ..color = arcColor.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12.0
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    canvas.drawArc(arcRect, -math.pi / 2, sweepAngle, false, glowPaint);

    final arcShader = SweepGradient(
      startAngle: -math.pi / 2,
      endAngle: -math.pi / 2 + sweepAngle,
      colors: [
        arcColor.withValues(alpha: 0.5),
        arcColor,
        const Color(0xFF9DF2E9),
      ],
      stops: const [0.0, 0.7, 1.0],
    ).createShader(arcRect);

    final arcPaint = Paint()
      ..shader = arcShader
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arcRect, -math.pi / 2, sweepAngle, false, arcPaint);

    final tipAngle = (-math.pi / 2) + sweepAngle;
    final tipPoint = Offset(
      center.dx + math.cos(tipAngle) * radius,
      center.dy + math.sin(tipAngle) * radius,
    );

    canvas.drawCircle(
      tipPoint,
      5.5,
      Paint()
        ..color = const Color(0xFF9DF2E9).withValues(alpha: 0.8)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(
      tipPoint,
      3.0,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _ScanGaugePainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
