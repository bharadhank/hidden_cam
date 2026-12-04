import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../models/scan_method.dart';
import '../services/scan_service.dart';
import '../widgets/primary_button.dart';
import '../widgets/rounded_card.dart';
import '../guide/guide.dart';
import 'active_scanning_screen.dart';

class ScanMethodSelectionScreen extends StatefulWidget {
  const ScanMethodSelectionScreen({super.key});

  @override
  State<ScanMethodSelectionScreen> createState() =>
      _ScanMethodSelectionScreenState();
}

class _ScanMethodSelectionScreenState extends State<ScanMethodSelectionScreen> {
  ScanMethod _selectedMethod = ScanMethod.availableMethods.first;
  late FemaleGuideAnimationController _ariaController;

  @override
  void initState() {
    super.initState();
    _ariaController = FemaleGuideAnimationController(
      initialState: GuideAnimationState.explaining,
      initialSpeechText:
          'Aria Tip: Select an individual check or run all supported checks together.',
    );
  }

  @override
  void dispose() {
    _ariaController.dispose();
    super.dispose();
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

                    // Hardware Check Readiness Banner (no repeated character image)
                    RoundedCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      backgroundColor: AppColors.surfaceContainerLow,
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: const BoxDecoration(
                              color: AppColors.surfaceContainer,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.sensors_rounded,
                              size: 22,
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
                                SizedBox(height: 3),
                                Text(
                                  'Each method uses real phone sensors (camera, magnetometer, Wi-Fi, BLE) and reports unsupported features honestly.',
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
                    ),

                    const SizedBox(height: 18),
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
