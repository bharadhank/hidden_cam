import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../models/scan_method.dart';
import '../models/scan_result_model.dart';
import '../services/scan_service.dart';
import '../controllers/shield_animation_controller.dart';
import '../widgets/primary_button.dart';
import '../guide/guide.dart';
import 'processing_screen.dart';

class ActiveScanningScreen extends StatefulWidget {
  final ScanMethod method;
  final ScanResultType desiredOutcome;

  const ActiveScanningScreen({
    super.key,
    required this.method,
    this.desiredOutcome = ScanResultType.normal,
  });

  @override
  State<ActiveScanningScreen> createState() => _ActiveScanningScreenState();
}

class _ActiveScanningScreenState extends State<ActiveScanningScreen>
    with SingleTickerProviderStateMixin {
  final ScanService _scanService = ScanService();
  late FemaleGuideAnimationController _ariaGuideController;
  late AnimationController _radarSweepController;
  bool _showGuideAvatar = true;

  @override
  void initState() {
    super.initState();
    _ariaGuideController = FemaleGuideAnimationController(
      initialState: GuideAnimationState.scanning,
      initialSpeechText: 'Attentive scan in progress. Keep moving steadily.',
    );
    _radarSweepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
    _startScan();
  }

  void _startScan() {
    _scanService.startScan(
      desiredResultType: widget.desiredOutcome,
      onComplete: (result) {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (ctx, anim, secAnim) => ProcessingScreen(result: result),
            transitionsBuilder: (ctx, anim, secAnim, child) {
              return FadeTransition(opacity: anim, child: child);
            },
            transitionDuration: const Duration(milliseconds: 350),
          ),
        );
      },
    );
  }

  void _stopScanEarly() {
    _scanService.stopScan();
    final currentResult = ScanResultModel(
      id: 'SL-${DateTime.now().millisecondsSinceEpoch % 10000}',
      timestamp: DateTime.now(),
      type: widget.desiredOutcome,
      methodTitle: widget.method.title,
      location: 'Inspected Zone',
      detailsNotes: 'Scan ended manually by user.',
      isDemo: true,
    );

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ProcessingScreen(result: currentResult),
      ),
    );
  }

  @override
  void dispose() {
    _radarSweepController.dispose();
    _ariaGuideController.dispose();
    _scanService.stopScan();
    super.dispose();
  }

  int _phaseIndex(int progress) {
    if (progress < 25) return 0;
    if (progress < 50) return 1;
    if (progress < 75) return 2;
    return 3;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _scanService,
      builder: (context, _) {
        final telemetry = _scanService.currentTelemetry;
        final activePhase = _phaseIndex(telemetry.progress);

        return Scaffold(
          backgroundColor: AppColors.warmCream,
          appBar: AppBar(
            backgroundColor: AppColors.warmCream,
            elevation: 0,
            scrolledUnderElevation: 0,
            title: Text(
              widget.method.title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.deepForestGreen,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              onPressed: () {
                _scanService.stopScan();
                Navigator.pop(context);
              },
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
                        final pulse =
                            0.45 + 0.55 * math.sin(_radarSweepController.value * 2 * math.pi).abs();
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
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Dark-Botanical Precision Radar Viewport
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF17332C),
                          AppColors.deepForestGreen,
                          Color(0xFF1D433B),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: AppColors.naturalTeal.withValues(alpha: 0.35),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.deepForestGreen.withValues(alpha: 0.24),
                          blurRadius: 24,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        // Top HUD Row: Phase indicator + Segmented Mode Toggle
                        Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Icon(
                                    widget.method.icon,
                                    size: 15,
                                    color: const Color(0xFF7BE0D6),
                                  ),
                                  const SizedBox(width: 7),
                                  Flexible(
                                    child: Text(
                                      'SWEEP ${activePhase + 1} OF 4',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFA7DCD4),
                                        letterSpacing: 1.0,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            _buildModeSwitch(),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // Central Radar + Progress Arc + Avatar/Shield
                        SizedBox(
                          width: 238,
                          height: 238,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              // Rotating radar sweep + concentric grid
                              AnimatedBuilder(
                                animation: _radarSweepController,
                                builder: (context, _) {
                                  return CustomPaint(
                                    size: const Size(238, 238),
                                    painter: _RadarSweepPainter(
                                      sweepProgress: _radarSweepController.value,
                                      accentColor: const Color(0xFF67D8CD),
                                    ),
                                  );
                                },
                              ),

                              // Outer circular progress gauge
                              CustomPaint(
                                size: const Size(238, 238),
                                painter: _ScanGaugePainter(
                                  progress: telemetry.progress / 100.0,
                                  arcColor: const Color(0xFF5EC9BE),
                                  trackColor: Colors.white.withValues(alpha: 0.14),
                                ),
                              ),

                              // Center Visual (Aria 3D Guide or 3D Shield)
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 280),
                                child: _showGuideAvatar
                                    ? ClipOval(
                                        key: const ValueKey('aria-stage'),
                                        child: SizedBox(
                                          width: 178,
                                          height: 178,
                                          child: Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              const ScanRingsWidget(
                                                size: 176,
                                                isScanning: true,
                                                ringColor: Color(0xFF67D8CD),
                                              ),
                                              FemaleGuide3DWidget(
                                                controller: _ariaGuideController,
                                                height: 172,
                                                enableTouch: false,
                                                showSpeechBubble: false,
                                              ),
                                            ],
                                          ),
                                        ),
                                      )
                                    : const SizedBox(
                                        key: ValueKey('shield-stage'),
                                        child: Shield3DWidget(
                                          state: ShieldState.scanning,
                                          size: 122,
                                          showRings: true,
                                        ),
                                      ),
                              ),

                              // Floating numeric readout pill at bottom edge of ring
                              Positioned(
                                bottom: 2,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF102822),
                                    borderRadius: BorderRadius.circular(9999),
                                    border: Border.all(
                                      color: const Color(0xFF67D8CD).withValues(alpha: 0.55),
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.25),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${telemetry.progress}%',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                          fontFeatures: [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _SignalBarsIndicator(
                                        phase: _radarSweepController,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Live Telemetry Status Box inside Hero
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                telemetry.statusText,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Move slowly near vents, mirrors, clocks & outlets',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11.5,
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

                  const SizedBox(height: 14),

                  // 4-Phase Progress Stepper
                  _PhaseStepperStrip(activePhase: activePhase),

                  const SizedBox(height: 14),

                  // Live Telemetry Readouts (bound to ScanTelemetry)
                  Row(
                    children: [
                      Expanded(
                        child: _TelemetryTile(
                          icon: Icons.wifi_tethering_rounded,
                          iconColor: AppColors.naturalTeal,
                          label: 'RF Spectrum',
                          value: telemetry.rfStatus,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _TelemetryTile(
                          icon: Icons.filter_center_focus_rounded,
                          iconColor: AppColors.deepForestGreen,
                          label: 'Optical Lens',
                          value: telemetry.lensStatus,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // BLE & Ambient Signal Strip
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.outlineLight),
                      boxShadow: [AppColors.softShadow],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: const BoxDecoration(
                            color: AppColors.surfaceContainer,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.bluetooth_searching_rounded,
                            size: 18,
                            color: AppColors.naturalTeal,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'BLE Proximity & Signal Floor',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textTertiary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${telemetry.bleCount} active nodes · ${telemetry.signalDbm.toInt()} dBm',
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
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(9999),
                          ),
                          child: const Text(
                            'Nominal',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.naturalTeal,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Stop Scan CTA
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
    );
  }

  Widget _buildModeSwitch() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _modePill(
            label: 'Aria',
            icon: Icons.person_rounded,
            selected: _showGuideAvatar,
            onTap: () => setState(() => _showGuideAvatar = true),
          ),
          _modePill(
            label: 'Shield',
            icon: Icons.shield_rounded,
            selected: !_showGuideAvatar,
            onTap: () => setState(() => _showGuideAvatar = false),
          ),
        ],
      ),
    );
  }

  Widget _modePill({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF5EC9BE) : Colors.transparent,
          borderRadius: BorderRadius.circular(9999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: selected ? const Color(0xFF102822) : Colors.white.withValues(alpha: 0.8),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: selected ? const Color(0xFF102822) : Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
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
              'What it can detect:\n${widget.method.canDetect}',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.deepForestGreen,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'What it cannot detect:\n${widget.method.cannotDetect}',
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

class _TelemetryTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  const _TelemetryTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.outlineLight),
        boxShadow: [AppColors.softShadow],
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: AppColors.surfaceContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textTertiary,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.deepForestGreen,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PhaseStepperStrip extends StatelessWidget {
  final int activePhase;
  static const List<String> _labels = ['Calibrate', 'RF Band', 'Optics', 'Verify'];

  const _PhaseStepperStrip({required this.activePhase});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineLight),
        boxShadow: [AppColors.softShadow],
      ),
      child: Row(
        children: List.generate(_labels.length, (index) {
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
                  Text(
                    _labels[index],
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: isCurrent || isDone ? FontWeight.w700 : FontWeight.w500,
                      color: isCurrent || isDone
                          ? AppColors.deepForestGreen
                          : AppColors.textTertiary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
            final wave = math.sin((phase.value * 2 * math.pi) + (index * 1.1)).abs();
            final barHeight = 5.0 + (wave * 7.0);
            return Container(
              width: 2.5,
              height: barHeight,
              margin: const EdgeInsets.symmetric(horizontal: 1),
              decoration: BoxDecoration(
                color: const Color(0xFF67D8CD),
                borderRadius: BorderRadius.circular(99),
              ),
            );
          }),
        );
      },
    );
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

    // Concentric radar rings
    for (final factor in [0.42, 0.70, 0.96]) {
      canvas.drawCircle(center, maxRadius * factor, gridPaint);
    }

    // Crosshairs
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

    // Sweeping radar beam cone
    final sweepAngle = sweepProgress * 2 * math.pi;
    final rect = Rect.fromCircle(center: center, radius: maxRadius);
    final beamPaint = Paint()
      ..shader = SweepGradient(
        startAngle: 0.0,
        endAngle: math.pi / 2.4,
        colors: [
          Colors.transparent,
          accentColor.withValues(alpha: 0.22),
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

    // Track ring
    final groovePaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8.0
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, groovePaint);

    // Precision radial ticks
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
        Offset(center.dx + math.cos(angle) * rIn, center.dy + math.sin(angle) * rIn),
        Offset(center.dx + math.cos(angle) * rOut, center.dy + math.sin(angle) * rOut),
        tickPaint,
      );
    }

    if (progress <= 0.001) return;

    final sweepAngle = 2 * math.pi * progress;
    final arcRect = Rect.fromCircle(center: center, radius: radius);

    // Ambient glow
    final glowPaint = Paint()
      ..color = arcColor.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12.0
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    canvas.drawArc(arcRect, -math.pi / 2, sweepAngle, false, glowPaint);

    // Luminous progress arc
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

    // Tip spark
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
