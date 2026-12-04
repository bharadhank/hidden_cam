import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../services/storage_service.dart';
import '../widgets/primary_button.dart';
import '../guide/guide.dart';
import 'main_navigation_shell.dart';

class OnboardingScreen extends StatefulWidget {
  final int initialPage;

  const OnboardingScreen({super.key, this.initialPage = 0});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage;
    _pageController = PageController(initialPage: widget.initialPage);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onPageChanged(int page) {
    setState(() => _currentPage = page);
  }

  void _finishOnboarding() {
    StorageService().setCompletedOnboarding(true);
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (ctx, anim, secAnim) => const MainNavigationShell(),
        transitionsBuilder: (ctx, anim, secAnim, child) {
          return FadeTransition(opacity: anim, child: child);
        },
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );
  }

  void _nextPage() {
    if (_currentPage < 2) {
      _pageController.animateToPage(
        _currentPage + 1,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOut,
      );
    } else {
      _finishOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.warmCream,
      body: SafeArea(
        child: Column(
          children: [
            // Header: SafeLens logo & Skip action
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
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
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.deepForestGreen,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: _finishOnboarding,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      backgroundColor: AppColors.surfaceContainerLow,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                    ),
                    child: const Text(
                      'Skip',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // PageView content (distinct visual per step, no repeated image)
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: _onPageChanged,
                children: [
                  _buildOnboardingStep(
                    hero: const GuideFallbackWidget(
                      state: GuideAnimationState.greeting,
                      speechText: "Hello! I'm Aria, your SafeLens guide.",
                      height: 245,
                      isReducedMotion: true,
                      imageAsset: 'assets/images/screen_4.jpg',
                    ),
                    title: 'Know your space.',
                    subtitle:
                        'SafeLens helps you become more aware of your surroundings with gentle clarity.',
                  ),
                  _buildOnboardingStep(
                    hero: _buildCapabilitiesShowcase(),
                    title: 'Check with confidence.',
                    subtitle:
                        'Run guided camera, infrared, magnetometer, and local Wi-Fi/Bluetooth checks using real device hardware.',
                  ),
                  _buildOnboardingStep(
                    hero: _buildPrivacyVaultShowcase(),
                    title: 'Your privacy matters.',
                    subtitle:
                        'All assessments run strictly on your phone. No camera feeds or room scans leave your device.',
                  ),
                ],
              ),
            ),

            // Footer pagination dots, primary button, trust badge
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(3, (index) {
                      final isActive = _currentPage == index;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        height: 6,
                        width: isActive ? 28 : 6,
                        decoration: BoxDecoration(
                          color: isActive
                              ? AppColors.naturalTeal
                              : AppColors.softSageGreen.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(9999),
                        ),
                      );
                    }),
                  ),

                  const SizedBox(height: 20),

                  PrimaryButton(
                    text: _currentPage == 2 ? 'Get Started' : 'Next',
                    icon: Icons.arrow_forward_rounded,
                    onPressed: _nextPage,
                  ),

                  const SizedBox(height: 12),

                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 15,
                        color: AppColors.naturalTeal,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Privacy-first & non-invasive assessment',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOnboardingStep({
    required Widget hero,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            hero,
            const SizedBox(height: 22),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: AppColors.deepForestGreen,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCapabilitiesShowcase() {
    const items = [
      (
        Icons.flashlight_on_outlined,
        'Camera + Flashlight',
        'Visual lens reflection sweep'
      ),
      (
        Icons.visibility_outlined,
        'Infrared Check',
        'Hardware-dependent IR check'
      ),
      (
        Icons.explore_outlined,
        'Magnetic Sensor',
        'Live magnetometer flux (µT)'
      ),
      (
        Icons.wifi_tethering_rounded,
        'Wi-Fi + Bluetooth',
        'Local network & BLE discovery'
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.outlineLight),
        boxShadow: [AppColors.softShadow],
      ),
      child: Column(
        children: List.generate(items.length, (i) {
          final item = items[i];
          return Padding(
            padding: EdgeInsets.only(bottom: i == items.length - 1 ? 0 : 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: AppColors.surfaceContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(item.$1, size: 19, color: AppColors.naturalTeal),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.$2,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.deepForestGreen,
                        ),
                      ),
                      Text(
                        item.$3,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.check_circle_outline_rounded,
                  size: 16,
                  color: AppColors.naturalTeal,
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildPrivacyVaultShowcase() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF17352E),
            AppColors.deepForestGreen,
          ],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [AppColors.elevatedShadow],
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.10),
              border: Border.all(
                color: const Color(0xFF7BE0D6).withValues(alpha: 0.5),
                width: 1.5,
              ),
            ),
            child: const Icon(
              Icons.verified_user_rounded,
              size: 36,
              color: Color(0xFF7BE0D6),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '100% On-Device Processing',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: const [
              _PrivacyBadge(label: 'Zero Cloud Uploads'),
              _PrivacyBadge(label: 'No Video Saved'),
              _PrivacyBadge(label: 'Honest Limitations'),
            ],
          ),
        ],
      ),
    );
  }
}

class _PrivacyBadge extends StatelessWidget {
  final String label;

  const _PrivacyBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Color(0xFFD9F7F3),
        ),
      ),
    );
  }
}
