import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import 'guide_animation_state.dart';

/// Static portrait widget for the SafeLens Guide (Aria).
///
/// Renders the static guide illustration from [imageAsset] (defaulting to
/// `assets/images/screen_7.jpg`) with zero character movement or animation.
class GuideFallbackWidget extends StatelessWidget {
  final GuideAnimationState state;
  final String? speechText;
  final double height;
  final double width;
  final bool isReducedMotion;
  final bool isCircle;
  final String imageAsset;

  const GuideFallbackWidget({
    super.key,
    this.state = GuideAnimationState.idle,
    this.speechText,
    this.height = 240,
    this.width = double.infinity,
    this.isReducedMotion = false,
    this.isCircle = false,
    this.imageAsset = 'assets/images/screen_7.jpg',
  });

  Color _getStateAccentColor() {
    switch (state) {
      case GuideAnimationState.scanning:
        return AppColors.naturalTeal;
      case GuideAnimationState.processing:
        return const Color(0xFF5AB6AD);
      case GuideAnimationState.reassuring:
        return AppColors.softSageGreen;
      case GuideAnimationState.greeting:
        return AppColors.naturalTeal;
      case GuideAnimationState.explaining:
      case GuideAnimationState.pointing:
        return AppColors.softAmber;
      case GuideAnimationState.paused:
      case GuideAnimationState.idle:
        return AppColors.softSageGreen.withValues(alpha: 0.7);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accentColor = _getStateAccentColor();
    final bool showBubble = speechText != null && speechText!.isNotEmpty;

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool hasBoundedHeight = constraints.hasBoundedHeight;

        Widget avatarContent;
        if (isCircle) {
          final double circleSize = hasBoundedHeight
              ? (constraints.maxHeight - (showBubble ? 56 : 0)).clamp(30.0, height)
              : height;
          avatarContent = Container(
            width: circleSize,
            height: circleSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surfaceContainerLow,
              border: Border.all(
                color: accentColor.withValues(alpha: 0.75),
                width: 2,
              ),
              boxShadow: [AppColors.softShadow],
            ),
            child: ClipOval(
              child: Image.asset(
                imageAsset,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorBuilder: (context, error, stackTrace) {
                  return _buildVectorFallback(accentColor, isCompact: true);
                },
              ),
            ),
          );
        } else {
          avatarContent = Container(
            height: hasBoundedHeight ? null : height,
            width: width,
            alignment: Alignment.center,
            child: Container(
              height: hasBoundedHeight ? null : height,
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: accentColor.withValues(alpha: 0.35),
                  width: 1.5,
                ),
                boxShadow: [AppColors.softShadow],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22.5),
                child: Image.asset(
                  imageAsset,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  errorBuilder: (context, error, stackTrace) {
                    return _buildVectorFallback(accentColor);
                  },
                ),
              ),
            ),
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showBubble)
              Container(
                margin: const EdgeInsets.only(bottom: 12, left: 16, right: 16),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.outlineLight),
                  boxShadow: [AppColors.softShadow],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        speechText!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.deepForestGreen,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (hasBoundedHeight)
              Expanded(child: avatarContent)
            else
              avatarContent,
          ],
        );
      },
    );
  }

  Widget _buildVectorFallback(Color accentColor, {bool isCompact = false}) {
    if (isCompact) {
      return Icon(
        Icons.person_rounded,
        size: height * 0.55,
        color: AppColors.naturalTeal,
      );
    }
    return Container(
      width: height * 0.85,
      height: height,
      color: AppColors.surfaceContainerLow,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.shield_rounded,
            size: height * 0.25,
            color: AppColors.naturalTeal,
          ),
          const SizedBox(height: 8),
          const Text(
            'Aria Guide',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.deepForestGreen,
            ),
          ),
        ],
      ),
    );
  }
}
