import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../models/scan_method.dart';
import '../services/hardware_scanner_channel.dart';
import '../services/scan_service.dart';
import '../widgets/primary_button.dart';
import '../widgets/rounded_card.dart';
import 'active_scanning_screen.dart';

class ScanMethodSelectionScreen extends StatefulWidget {
  const ScanMethodSelectionScreen({super.key});

  @override
  State<ScanMethodSelectionScreen> createState() =>
      _ScanMethodSelectionScreenState();
}

class _ScanMethodSelectionScreenState extends State<ScanMethodSelectionScreen> {
  ScanMethod _selectedMethod = ScanMethod.availableMethods.first;
  final TextEditingController _locationController = TextEditingController();
  String _selectedPreset = 'Inspected Space';
  bool? _hasCamera;
  bool? _hasFlash;
  bool? _hasMagnetometer;

  static const List<String> _spacePresets = [
    'Inspected Space',
    'Hotel Room',
    'Bathroom',
    'Dressing Area',
    'Living Room',
  ];

  @override
  void initState() {
    super.initState();
    _probeCapabilities();
  }

  @override
  void dispose() {
    _locationController.dispose();
    super.dispose();
  }

  bool get _isFlutterTest =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  Future<void> _probeCapabilities() async {
    if (_isFlutterTest || !HardwareScannerChannel.isAndroidPlatform) return;
    try {
      final cam = await HardwareScannerChannel.getCameraCapabilities();
      final sensor = await HardwareScannerChannel.getSensorCapabilities();
      if (!mounted) return;
      setState(() {
        _hasCamera = cam['hasCamera'] == true;
        _hasFlash = cam['hasFlash'] == true;
        _hasMagnetometer = sensor['hasMagnetometer'] == true;
      });
    } catch (_) {}
  }

  String get _effectiveLocation {
    final custom = _locationController.text.trim();
    return custom.isNotEmpty ? custom : _selectedPreset;
  }

  Widget _buildCapabilityChip(IconData icon, String label, bool? ready) {
    final Color bg = ready == null
        ? AppColors.surfaceContainer
        : (ready ? AppColors.surfaceContainer : AppColors.amberLight);
    final Color fg = ready == null
        ? AppColors.textSecondary
        : (ready ? AppColors.naturalTeal : AppColors.softAmber);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.warmCream,
      appBar: AppBar(
        title: const Text('Choose Scan Method'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Inspection Methods',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.deepForestGreen,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Select a supported device check. Results reflect only actual sensor readings and permissions.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Hardware Check Readiness Banner
                    RoundedCard(
                      padding: const EdgeInsets.all(16),
                      backgroundColor: AppColors.surfaceContainerLow,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: const BoxDecoration(
                                  color: AppColors.surfaceContainer,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.sensors_rounded,
                                  size: 21,
                                  color: AppColors.naturalTeal,
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Hardware-Assisted Checks',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.deepForestGreen,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Real phone sensors are used and unsupported hardware is reported transparently.',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textSecondary,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _buildCapabilityChip(
                                Icons.camera_alt_outlined,
                                _hasCamera == false
                                    ? 'No Camera'
                                    : (_hasFlash == true
                                        ? 'Camera + Flash'
                                        : 'Camera'),
                                _hasCamera,
                              ),
                              _buildCapabilityChip(
                                Icons.explore_outlined,
                                _hasMagnetometer == false
                                    ? 'No Magnetometer'
                                    : 'Magnetometer',
                                _hasMagnetometer,
                              ),
                              _buildCapabilityChip(
                                Icons.wifi_tethering_rounded,
                                'Wi-Fi & BLE',
                                null,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Space / Room Tag Selector
                    RoundedCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.place_outlined,
                                size: 16,
                                color: AppColors.naturalTeal,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Space Being Checked',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.deepForestGreen,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: _spacePresets.map((preset) {
                                final active =
                                    _locationController.text.trim().isEmpty &&
                                        _selectedPreset == preset;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    label: Text(preset),
                                    selected: active,
                                    selectedColor: AppColors.naturalTeal,
                                    backgroundColor:
                                        AppColors.surfaceContainerLow,
                                    labelStyle: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: active
                                          ? Colors.white
                                          : AppColors.deepForestGreen,
                                    ),
                                    side: BorderSide.none,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(9999),
                                    ),
                                    onSelected: (_) {
                                      setState(() {
                                        _selectedPreset = preset;
                                        _locationController.clear();
                                      });
                                    },
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _locationController,
                            onChanged: (_) => setState(() {}),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.deepForestGreen,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: 'Or type custom room name (optional)...',
                              hintStyle: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                              filled: true,
                              fillColor: AppColors.surfaceContainerLow,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),
                    ...ScanMethod.availableMethods.map((method) {
                      final isSelected = _selectedMethod.type == method.type;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: RoundedCard(
                          onTap: () {
                            setState(() => _selectedMethod = method);
                          },
                          padding: const EdgeInsets.all(18),
                          border: isSelected
                              ? Border.all(color: AppColors.naturalTeal, width: 2)
                              : null,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppColors.naturalTeal
                                          : AppColors.surfaceContainer,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      method.icon,
                                      color: isSelected
                                          ? Colors.white
                                          : AppColors.deepForestGreen,
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                method.title,
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.deepForestGreen,
                                                ),
                                              ),
                                            ),
                                            if (method.isRecommended)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: AppColors.surfaceContainerHigh,
                                                  borderRadius:
                                                      BorderRadius.circular(9999),
                                                ),
                                                child: const Text(
                                                  'Recommended',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppColors.naturalTeal,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          method.subtitle,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                            height: 1.4,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isSelected
                                            ? AppColors.naturalTeal
                                            : AppColors.outline,
                                        width: 2,
                                      ),
                                      color: isSelected
                                          ? AppColors.naturalTeal
                                          : Colors.transparent,
                                    ),
                                    child: isSelected
                                        ? const Icon(
                                            Icons.check,
                                            size: 14,
                                            color: Colors.white,
                                          )
                                        : null,
                                  ),
                                ],
                              ),

                              const SizedBox(height: 14),
                              const Divider(height: 1, color: AppColors.outlineLight),
                              const SizedBox(height: 12),

                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: 15,
                                    color: AppColors.naturalTeal,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: RichText(
                                      text: TextSpan(
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                          height: 1.4,
                                        ),
                                        children: [
                                          const TextSpan(
                                            text: 'What it checks: ',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.deepForestGreen,
                                            ),
                                          ),
                                          TextSpan(text: method.canDetect),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 6),

                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.info_outline_rounded,
                                    size: 15,
                                    color: AppColors.textTertiary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: RichText(
                                      text: TextSpan(
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                          height: 1.4,
                                        ),
                                        children: [
                                          const TextSpan(
                                            text: 'Limitations: ',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.deepForestGreen,
                                            ),
                                          ),
                                          TextSpan(text: method.cannotDetect),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),

                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),

            // Persistent Start Scan Action
            Padding(
              padding: const EdgeInsets.all(20),
              child: PrimaryButton(
                text: 'Start Selected Scan',
                icon: Icons.play_arrow_rounded,
                onPressed: () {
                  ScanService().selectMethod(_selectedMethod);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ActiveScanningScreen(
                        method: _selectedMethod,
                        locationLabel: _effectiveLocation,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
