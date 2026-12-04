import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:hidden_cam/services/optical_frame_analyzer.dart';

void main() {
  group('OpticalFrameAnalyzer YUV420 Tests', () {
    test('handles empty or invalid frame dimensions safely', () {
      final empty = OpticalFrameAnalyzer.analyzeYuv420(
        width: 0,
        height: 0,
        yBytes: Uint8List(0),
        yRowStride: 0,
      );
      expect(empty.meanLuma, 0);
      expect(empty.hotspotCount, 0);
      expect(empty.hasConcentratedGlint, isFalse);
    });

    test('uniform dark frame reports low light and zero hotspots', () {
      const w = 160;
      const h = 120;
      final y = Uint8List.fromList(List.filled(w * h, 24));
      final stats = OpticalFrameAnalyzer.analyzeYuv420(
        width: w,
        height: h,
        yBytes: y,
        yRowStride: w,
      );

      expect(stats.meanLuma, closeTo(24.0, 0.5));
      expect(stats.isLowLight, isTrue);
      expect(stats.isBrightEnvironment, isFalse);
      expect(stats.hotspotCount, 0);
      expect(stats.hasConcentratedGlint, isFalse);
      expect(stats.hasIrCandidate, isFalse);
    });

    test('uniform bright wall does NOT trigger concentrated glint', () {
      const w = 160;
      const h = 120;
      final y = Uint8List.fromList(List.filled(w * h, 242));
      final stats = OpticalFrameAnalyzer.analyzeYuv420(
        width: w,
        height: h,
        yBytes: y,
        yRowStride: w,
      );

      expect(stats.isBrightEnvironment, isTrue);
      expect(stats.hotspotCount, 0);
      expect(stats.hasConcentratedGlint, isFalse);
    });

    test('detects concentrated localized reflection inside center ROI', () {
      const w = 240;
      const h = 240;
      final y = Uint8List.fromList(List.filled(w * h, 45));

      // Paint a small 3x3 localized specular highlight right at center (120, 120)
      for (int dy = -1; dy <= 1; dy++) {
        for (int dx = -1; dx <= 1; dx++) {
          y[(120 + dy) * w + (120 + dx)] = 252;
        }
      }

      final stats = OpticalFrameAnalyzer.analyzeYuv420(
        width: w,
        height: h,
        yBytes: y,
        yRowStride: w,
      );

      expect(stats.roiPeakLuma, 252);
      expect(stats.contrastRatio, greaterThan(4.0));
      expect(stats.hotspotCount, 1);
      expect(stats.hasConcentratedGlint, isTrue);
      expect(stats.hotspots.first.nx, inInclusiveRange(0.45, 0.55));
      expect(stats.hotspots.first.ny, inInclusiveRange(0.45, 0.55));
    });

    test('detects violet/magenta tinted IR candidate in dim YUV420 frame', () {
      const w = 240;
      const h = 240;
      final y = Uint8List.fromList(List.filled(w * h, 28));
      final uvStride = w ~/ 2;
      final u = Uint8List.fromList(List.filled(uvStride * (h ~/ 2), 128));
      final v = Uint8List.fromList(List.filled(uvStride * (h ~/ 2), 128));

      // Small bright IR dot near (120, 120) with elevated Cb & Cr
      for (int dy = -2; dy <= 2; dy++) {
        for (int dx = -2; dx <= 2; dx++) {
          final py = 120 + dy;
          final px = 120 + dx;
          y[py * w + px] = 240;
          final uvIdx = (py >> 1) * uvStride + (px >> 1);
          u[uvIdx] = 165;
          v[uvIdx] = 172;
        }
      }

      final stats = OpticalFrameAnalyzer.analyzeYuv420(
        width: w,
        height: h,
        yBytes: y,
        yRowStride: w,
        uBytes: u,
        vBytes: v,
        uvRowStride: uvStride,
        uvPixelStride: 1,
      );

      expect(stats.isLowLight, isTrue);
      expect(stats.hotspotCount, 1);
      expect(stats.purpleHotspotCount, 1);
      expect(stats.hasIrCandidate, isTrue);
    });
  });

  group('OpticalFrameAnalyzer BGRA8888 & Temporal Tracker Tests', () {
    test('analyzes BGRA8888 frame with localized bright pixel cluster', () {
      const w = 120;
      const h = 120;
      final bgra = Uint8List(w * h * 4);
      // Fill dark gray (R=30, G=30, B=30)
      for (int i = 0; i < w * h; i++) {
        bgra[i * 4] = 30;
        bgra[i * 4 + 1] = 30;
        bgra[i * 4 + 2] = 30;
        bgra[i * 4 + 3] = 255;
      }
      // Localized white highlight at center (60, 60)
      for (int dy = -1; dy <= 1; dy++) {
        for (int dx = -1; dx <= 1; dx++) {
          final p = ((60 + dy) * w + (60 + dx)) * 4;
          bgra[p] = 255;
          bgra[p + 1] = 255;
          bgra[p + 2] = 255;
        }
      }

      final stats = OpticalFrameAnalyzer.analyzeBgra8888(
        width: w,
        height: h,
        bytes: bgra,
        rowStride: w * 4,
      );

      expect(stats.roiPeakLuma, greaterThanOrEqualTo(250));
      expect(stats.hotspotCount, 1);
      expect(stats.hasConcentratedGlint, isTrue);
    });

    test('OpticalTemporalTracker tracks frames, pulses, and resets cleanly', () {
      final tracker = OpticalTemporalTracker();
      const dark = OpticalFrameStats(
        meanLuma: 30,
        roiMeanLuma: 30,
        roiPeakLuma: 35,
        contrastRatio: 1.1,
        hotspotCount: 0,
        purpleHotspotCount: 0,
        hotspots: [],
      );
      const irDot = OpticalFrameStats(
        meanLuma: 32,
        roiMeanLuma: 34,
        roiPeakLuma: 242,
        contrastRatio: 7.1,
        hotspotCount: 1,
        purpleHotspotCount: 1,
        hotspots: [OpticalHotspot(nx: 0.5, ny: 0.5, luma: 242)],
      );

      tracker.recordFrame(dark);
      tracker.recordFrame(irDot);
      tracker.recordFrame(dark);
      tracker.recordFrame(irDot);

      expect(tracker.framesAnalyzed, 4);
      expect(tracker.irCandidateFrames, 2);
      expect(tracker.glintFrames, 2);
      expect(tracker.peakLumaObserved, 242);
      expect(tracker.pulseToggleCount, 3);

      final readings = tracker.toReadingsMap(isInfrared: true, torchOn: false);
      expect(readings['framesAnalyzed'], '4');
      expect(readings['irCandidateFrames'], '2');
      expect(readings['irPulseTransitions'], '3');

      tracker.reset();
      expect(tracker.framesAnalyzed, 0);
      expect(tracker.pulseToggleCount, 0);
    });
  });
}
