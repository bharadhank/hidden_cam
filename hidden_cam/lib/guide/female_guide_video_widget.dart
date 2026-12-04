import 'package:flutter/material.dart';
import 'guide_animation_state.dart';
import 'guide_fallback_widget.dart';

/// Static SafeLens Entry/Guide Portrait Widget.
///
/// Replaces the previous video playback widget with a clean static character
/// image (`assets/images/screen_4.jpg` by default) and zero auto-playing video.
class FemaleGuideVideoWidget extends StatelessWidget {
  final String videoAssetPath;
  final GuideAnimationState fallbackState;
  final String? speechText;
  final double height;
  final double width;
  final bool autoPlay;
  final bool looping;
  final bool isReducedMotion;
  final VoidCallback? onVideoFinished;
  final String imageAsset;

  const FemaleGuideVideoWidget({
    super.key,
    required this.videoAssetPath,
    this.fallbackState = GuideAnimationState.greeting,
    this.speechText,
    this.height = 280,
    this.width = double.infinity,
    this.autoPlay = false,
    this.looping = false,
    this.isReducedMotion = true,
    this.onVideoFinished,
    this.imageAsset = 'assets/images/screen_4.jpg',
  });

  @override
  Widget build(BuildContext context) {
    return GuideFallbackWidget(
      state: fallbackState,
      speechText: speechText,
      height: height,
      width: width,
      isReducedMotion: true,
      imageAsset: imageAsset,
    );
  }
}
