import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../services/storage_service.dart';
import '../models/scan_result_model.dart';
import '../widgets/primary_button.dart';
import '../widgets/rounded_card.dart';
import '../widgets/safety_tip_card.dart';
import '../guide/guide.dart';
import 'scan_method_selection_screen.dart';
import 'result_screen.dart';
import 'safety_steps_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback? onOpenScan;
  final VoidCallback? onOpenHistory;
  final VoidCallback? onOpenSettings;

  const HomeScreen({
    super.key,
    this.onOpenScan,
    this.onOpenHistory,
    this.onOpenSettings,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final StorageService _storage = StorageService();
  late FemaleGuideAnimationController _ariaGuideController;

  @override
  void initState() {
    super.initState();
    _ariaGuideController = FemaleGuideAnimationController(
      initialState: GuideAnimationState.idle,
      initialSpeechText: "Ready to check your space whenever you are.",
    );
  }

  @override
  void dispose() {
    _ariaGuideController.dispose();
    super.dispose();
  }

  String _timeOfDayGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  void _showAlertsSheet(List<ScanResultModel> history) {
    final flagged = history.where((e) => e.isFlagged).toList();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Recent Alerts & Activity',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.deepForestGreen,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (flagged.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.verified_user_rounded,
                        color: AppColors.naturalTeal,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'No flagged indicators in your saved scan history.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...flagged.take(3).map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: RoundedCard(
                          padding: const EdgeInsets.all(12),
                          onTap: () {
                            Navigator.pop(ctx);
                            ResultScreen.open(
                              context,
                              item,
                              openDeviceDetailsDirectly: true,
                            );
                          },
                          child: Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                color: AppColors.softAmber,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.methodTitle,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.deepForestGreen,
                                      ),
                                    ),
                                    Text(
                                      item.location,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded),
                            ],
                          ),
                        ),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _storage,
      builder: (context, _) {
        final history = _storage.getScanHistory();
        final recentScan = history.isNotEmpty ? history.first : null;
        final hasFlaggedAlert = history.any((e) => e.isFlagged);

        return Scaffold(
      backgroundColor: AppColors.warmCream,
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: [
            ClipOval(
              child: Image.asset(
                'assets/images/app_icon.png',
                width: 32,
                height: 32,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'SafeLens',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.deepForestGreen,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        actions: [
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_none_rounded, size: 22),
                tooltip: 'Recent alerts',
                onPressed: () => _showAlertsSheet(history),
              ),
              if (hasFlaggedAlert)
                Positioned(
                  right: 11,
                  top: 11,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.softAmber,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: InkWell(
              onTap: widget.onOpenSettings,
              borderRadius: BorderRadius.circular(9999),
              child: Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceContainerHigh,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.tune_rounded,
                  color: AppColors.deepForestGreen,
                  size: 18,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Greeting & Botanical Banner Card
              RoundedCard(
                padding: const EdgeInsets.all(20),
                child: Stack(
                  children: [
                    // Foliage background decorative silhouette
                    Positioned(
                      right: -10,
                      bottom: -10,
                      child: Opacity(
                        opacity: 0.15,
                        child: Icon(
                          Icons.local_florist_rounded,
                          size: 110,
                          color: AppColors.naturalTeal,
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              _timeOfDayGreeting(),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 5),
                            const Text('👋', style: TextStyle(fontSize: 14)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Stay aware.\nStay comfortable.',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepForestGreen,
                            height: 1.25,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'SafeLens helps you check your surroundings for possible suspicious devices.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Hero Guide & Scan Section with 3D Aria beside Scan Action
              RoundedCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Guide Info & Greeting
                        Expanded(
                          flex: 6,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceContainer,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.shield_rounded, size: 12, color: AppColors.naturalTeal),
                                    SizedBox(width: 4),
                                    Text(
                                      'Aria • Safety Guide',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.deepForestGreen,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Meet Aria',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.deepForestGreen,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Your friendly safety companion is ready to guide you through non-invasive checks.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Static Aria Guide portrait beside the primary Scan action
                        Expanded(
                          flex: 5,
                          child: SizedBox(
                            height: 148,
                            child: FemaleGuide3DWidget(
                              controller: _ariaGuideController,
                              height: 148,
                              enableTouch: false,
                              showSpeechBubble: false,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Primary "Scan Now" Button
                    PrimaryButton(
                      text: 'Scan Now',
                      icon: Icons.radar_rounded,
                      onPressed: () {
                        if (widget.onOpenScan != null) {
                          widget.onOpenScan!();
                        } else {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ScanMethodSelectionScreen(),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              const Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.fiber_manual_record,
                      size: 8,
                      color: AppColors.softSageGreen,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Ready to scan optical & radio signals',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              if (history.isNotEmpty) ...[
                Row(
                  children: [
                    _QuickStatPill(
                      label: 'Total Checks',
                      value: '${history.length}',
                      color: AppColors.deepForestGreen,
                      bgColor: AppColors.surfaceContainerLow,
                    ),
                    const SizedBox(width: 8),
                    _QuickStatPill(
                      label: 'Clear',
                      value: '${history.where((e) => e.isClean).length}',
                      color: AppColors.naturalTeal,
                      bgColor: AppColors.surfaceContainer,
                    ),
                    const SizedBox(width: 8),
                    _QuickStatPill(
                      label: 'Flagged',
                      value: '${history.where((e) => e.isFlagged).length}',
                      color: AppColors.softAmber,
                      bgColor: AppColors.amberLight,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
              ],

              // Section: Quick Safety Check
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Quick Safety Check',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.deepForestGreen,
                    ),
                  ),
                  GestureDetector(
                    onTap: widget.onOpenHistory,
                    child: const Text(
                      'Last activity',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textTertiary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // Recent Scan Card
              if (recentScan == null)
                RoundedCard(
                  onTap: () {
                    if (widget.onOpenScan != null) {
                      widget.onOpenScan!();
                    }
                  },
                  child: const Row(
                    children: [
                      Icon(
                        Icons.history_toggle_off_rounded,
                        color: AppColors.naturalTeal,
                        size: 24,
                      ),
                      SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'No scans recorded yet',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.deepForestGreen,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Tap Scan Now to inspect your space',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (recentScan != null)
                RoundedCard(
                  onTap: () => ResultScreen.open(
                    context,
                    recentScan,
                    openDeviceDetailsDirectly: true,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: recentScan.isFlagged
                              ? AppColors.amberLight
                              : recentScan.isInconclusive
                                  ? AppColors.surfaceContainerHigh
                                  : AppColors.surfaceContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          recentScan.isFlagged
                              ? Icons.warning_rounded
                              : recentScan.isInconclusive
                                  ? Icons.help_outline_rounded
                                  : Icons.check_circle_rounded,
                          color: recentScan.isFlagged
                              ? AppColors.softAmber
                              : recentScan.isInconclusive
                                  ? AppColors.textSecondary
                                  : AppColors.naturalTeal,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              recentScan.isFlagged
                                  ? 'Possible indicator noted'
                                  : recentScan.isInconclusive
                                      ? 'Unable to confirm'
                                      : 'No indicators found',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.deepForestGreen,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${recentScan.location} · ${recentScan.methodTitle}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.textTertiary,
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 20),

              // Section: Daily Habit / Quick Safety Tip
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Quick Safety Tip',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.deepForestGreen,
                    ),
                  ),
                  Text(
                    'Daily habit',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.naturalTeal,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              SafetyTipCard(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SafetyStepsScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(height: 16),

              // Environmental Awareness Card: Ambient Mode Active
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.eco_rounded,
                        color: AppColors.naturalTeal,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'On-Device Privacy Active',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.deepForestGreen,
                            ),
                          ),
                          Text(
                            'All checks run locally on your phone',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.naturalTeal,
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: const Text(
                        'Secured',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
        );
      },
    );
  }
}

class _QuickStatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final Color bgColor;

  const _QuickStatPill({
    required this.label,
    required this.value,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
