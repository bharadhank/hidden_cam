import 'package:flutter/material.dart';
import 'female_guide_animation_controller.dart';
import 'guide_fallback_widget.dart';

/// Static SafeLens Guide Portrait Widget (Aria).
///
/// Replaces the previous 3D moving character with the static illustration
/// (`assets/images/screen_7.jpg`) while preserving speech bubble updates
/// and tap callbacks.
class FemaleGuide3DWidget extends StatelessWidget {
  final FemaleGuideAnimationController controller;
  final double height;
  final double width;
  final bool enableTouch;
  final String? speechText;
  final bool? showSpeechBubble;
  final bool isReducedMotion;
  final VoidCallback? onTap;
  final String imageAsset;

  const FemaleGuide3DWidget({
    super.key,
    required this.controller,
    this.height = 320,
    this.width = double.infinity,
    this.enableTouch = false,
    this.speechText,
    this.showSpeechBubble,
    this.isReducedMotion = false,
    this.onTap,
    this.imageAsset = 'assets/images/screen_7.jpg',
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final bool showBubble =
            showSpeechBubble ?? (speechText != null && speechText!.isNotEmpty);
        final String? effectiveSpeech =
            showBubble ? (speechText ?? controller.speechText) : null;

        return GestureDetector(
          onTap: onTap,
          child: GuideFallbackWidget(
            state: controller.state,
            speechText: effectiveSpeech,
            height: height,
            width: width,
            isReducedMotion: true,
            imageAsset: imageAsset,
          ),
        );
      },
    );
  }
}
