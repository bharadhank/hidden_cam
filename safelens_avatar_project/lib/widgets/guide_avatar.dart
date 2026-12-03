import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'package:video_player/video_player.dart';

enum AvatarMode { video, interactive3D, fallback }

/// Hybrid avatar: use a rendered clip for expressive moments, or GLB for 3D viewing.
/// Put the rigged/animated model at assets/models/character_turnaround.glb and clips in assets/videos/.
class GuideAvatar extends StatefulWidget {
  const GuideAvatar({super.key, this.mode = AvatarMode.interactive3D, this.videoAsset = 'assets/videos/guide_wave.mp4', this.height = 300});
  final AvatarMode mode;
  final String videoAsset;
  final double height;
  @override State<GuideAvatar> createState() => _GuideAvatarState();
}

class _GuideAvatarState extends State<GuideAvatar> {
  VideoPlayerController? _video;
  bool _videoFailed = false;
  @override
  void initState() { super.initState(); if (widget.mode == AvatarMode.video) _initVideo(); }
  Future<void> _initVideo() async {
    try { final c = VideoPlayerController.asset(widget.videoAsset); _video = c; await c.initialize(); await c.setLooping(true); await c.play(); if (mounted) setState(() {}); }
    catch (_) { if (mounted) setState(() => _videoFailed = true); }
  }
  @override void dispose() { _video?.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    if (widget.mode == AvatarMode.video && !_videoFailed && _video?.value.isInitialized == true) {
      return SizedBox(height: widget.height, child: ClipRRect(borderRadius: BorderRadius.circular(24), child: FittedBox(fit: BoxFit.contain, child: SizedBox(width: _video!.value.size.width, height: _video!.value.size.height, child: VideoPlayer(_video!)))));
    }
    if (widget.mode == AvatarMode.interactive3D) {
      return SizedBox(height: widget.height, child: ClipRRect(borderRadius: BorderRadius.circular(24), child: ModelViewer(
        src: 'assets/models/character_turnaround.glb', alt: 'SafeLens friendly guide character',
        autoRotate: true, cameraControls: true, ar: false, backgroundColor: const Color(0xFFF7F3E8),
        disableZoom: true, shadowIntensity: 0.8,
      )));
    }
    return SizedBox(height: widget.height, child: const Center(child: Icon(Icons.person, size: 110, color: Color(0xFF4F8F89))));
  }
}
