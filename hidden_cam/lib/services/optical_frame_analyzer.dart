import 'dart:math' as math;
import 'dart:typed_data';
import 'package:camera/camera.dart';

class OpticalHotspot {
  /// Normalized coordinates (0.0 .. 1.0) inside the full camera frame.
  final double nx;
  final double ny;
  final int luma;

  const OpticalHotspot({
    required this.nx,
    required this.ny,
    required this.luma,
  });
}

class OpticalFrameStats {
  final double meanLuma;
  final double roiMeanLuma;
  final int roiPeakLuma;
  final double contrastRatio;
  final int hotspotCount;
  final int purpleHotspotCount;
  final List<OpticalHotspot> hotspots;

  const OpticalFrameStats({
    required this.meanLuma,
    required this.roiMeanLuma,
    required this.roiPeakLuma,
    required this.contrastRatio,
    required this.hotspotCount,
    required this.purpleHotspotCount,
    required this.hotspots,
  });

  bool get isLowLight => meanLuma < 55.0;
  bool get isBrightEnvironment => meanLuma > 135.0;

  /// True only when one or more small, intense localized highlights appear
  /// against a measurably darker surrounding ROI (filters out broad white walls).
  bool get hasConcentratedGlint =>
      hotspotCount >= 1 &&
      hotspotCount <= 6 &&
      roiPeakLuma >= 232 &&
      contrastRatio >= 1.85;

  /// True when a dim scene contains a localized bright or violet-tinted point source.
  bool get hasIrCandidate =>
      meanLuma <= 125.0 &&
      (purpleHotspotCount >= 1 ||
          (hotspotCount >= 1 &&
              hotspotCount <= 4 &&
              roiPeakLuma >= 215 &&
              contrastRatio >= 2.0));
}

/// Pure-Dart YUV420 / BGRA8888 frame analyzer for optical reflection & IR assist.
class OpticalFrameAnalyzer {
  static OpticalFrameStats? analyzeCameraImage(CameraImage image) {
    if (image.width <= 0 || image.height <= 0 || image.planes.isEmpty) {
      return null;
    }

    if (image.format.group == ImageFormatGroup.yuv420 ||
        image.planes.length >= 3) {
      final yPlane = image.planes[0];
      final uPlane = image.planes.length > 1 ? image.planes[1] : null;
      final vPlane = image.planes.length > 2 ? image.planes[2] : null;
      return analyzeYuv420(
        width: image.width,
        height: image.height,
        yBytes: yPlane.bytes,
        yRowStride: yPlane.bytesPerRow,
        uBytes: uPlane?.bytes,
        vBytes: vPlane?.bytes,
        uvRowStride: uPlane?.bytesPerRow ?? 0,
        uvPixelStride: uPlane?.bytesPerPixel ?? 1,
      );
    }

    if (image.format.group == ImageFormatGroup.bgra8888) {
      final plane = image.planes[0];
      return analyzeBgra8888(
        width: image.width,
        height: image.height,
        bytes: plane.bytes,
        rowStride: plane.bytesPerRow,
      );
    }

    return null;
  }

  /// Analyzes an Android/standard YUV420 frame buffer cleanly without UI jank.
  static OpticalFrameStats analyzeYuv420({
    required int width,
    required int height,
    required Uint8List yBytes,
    required int yRowStride,
    Uint8List? uBytes,
    Uint8List? vBytes,
    int uvRowStride = 0,
    int uvPixelStride = 1,
  }) {
    if (width <= 0 || height <= 0 || yBytes.isEmpty || yRowStride <= 0) {
      return const OpticalFrameStats(
        meanLuma: 0,
        roiMeanLuma: 0,
        roiPeakLuma: 0,
        contrastRatio: 1.0,
        hotspotCount: 0,
        purpleHotspotCount: 0,
        hotspots: [],
      );
    }

    final int step = math.max(2, math.min(width, height) ~/ 120);
    final int roiLeft = (width * 0.25).round();
    final int roiRight = (width * 0.75).round();
    final int roiTop = (height * 0.25).round();
    final int roiBottom = (height * 0.75).round();

    int totalSum = 0;
    int totalCount = 0;
    int roiSum = 0;
    int roiCount = 0;
    int roiPeak = 0;

    for (int y = 0; y < height; y += step) {
      final int rowBase = y * yRowStride;
      if (rowBase >= yBytes.length) break;
      final bool inRoiY = y >= roiTop && y < roiBottom;
      for (int x = 0; x < width; x += step) {
        final int idx = rowBase + x;
        if (idx >= yBytes.length) break;
        final int luma = yBytes[idx];
        totalSum += luma;
        totalCount++;
        if (inRoiY && x >= roiLeft && x < roiRight) {
          roiSum += luma;
          roiCount++;
          if (luma > roiPeak) roiPeak = luma;
        }
      }
    }

    final double meanLuma = totalCount > 0 ? totalSum / totalCount : 0.0;
    final double roiMean = roiCount > 0 ? roiSum / roiCount : meanLuma;
    final double contrast = roiPeak / math.max(roiMean, 12.0);

    // Localized hotspot scan inside ROI (clusters separated by at least roiWidth/6)
    final int threshold = math.max(
      215,
      math.min(248, (roiMean + 70).round()),
    );
    final int minClusterDistSq =
        math.pow(math.max(12, (roiRight - roiLeft) ~/ 6), 2).toInt();

    final List<OpticalHotspot> hotspots = [];
    final List<int> hotspotPxX = [];
    final List<int> hotspotPxY = [];
    int purpleHotspots = 0;

    for (int y = roiTop; y < roiBottom; y += step) {
      final int rowBase = y * yRowStride;
      if (rowBase >= yBytes.length) break;
      for (int x = roiLeft; x < roiRight; x += step) {
        final int idx = rowBase + x;
        if (idx >= yBytes.length) break;
        final int luma = yBytes[idx];
        if (luma < threshold) continue;

        // Compare against 4-neighbor ring (2*step away) to reject broad flat illumination
        final int ringOffset = step * 3;
        int surroundSum = 0;
        int surroundN = 0;
        for (final pair in [
          (x - ringOffset, y),
          (x + ringOffset, y),
          (x, y - ringOffset),
          (x, y + ringOffset),
        ]) {
          final sx = pair.$1;
          final sy = pair.$2;
          if (sx >= 0 && sx < width && sy >= 0 && sy < height) {
            final sIdx = (sy * yRowStride) + sx;
            if (sIdx >= 0 && sIdx < yBytes.length) {
              surroundSum += yBytes[sIdx];
              surroundN++;
            }
          }
        }
        final double localSurround =
            surroundN > 0 ? surroundSum / surroundN : roiMean;
        if (luma - localSurround < 38.0) continue;

        bool tooClose = false;
        for (int i = 0; i < hotspotPxX.length; i++) {
          final dx = x - hotspotPxX[i];
          final dy = y - hotspotPxY[i];
          if ((dx * dx) + (dy * dy) < minClusterDistSq) {
            tooClose = true;
            break;
          }
        }
        if (tooClose) continue;

        hotspotPxX.add(x);
        hotspotPxY.add(y);
        hotspots.add(
          OpticalHotspot(
            nx: x / width,
            ny: y / height,
            luma: luma,
          ),
        );

        if (uBytes != null &&
            vBytes != null &&
            uvRowStride > 0 &&
            uvPixelStride > 0) {
          final int uvIdx =
              ((y >> 1) * uvRowStride) + ((x >> 1) * uvPixelStride);
          if (uvIdx >= 0 &&
              uvIdx < uBytes.length &&
              uvIdx < vBytes.length) {
            final int u = uBytes[uvIdx];
            final int v = vBytes[uvIdx];
            // Near-IR light on silicon CMOS sensors frequently maps to violet/magenta
            // (elevated Cb/Cr chroma above neutral 128).
            if (u >= 136 && v >= 136) {
              purpleHotspots++;
            }
          }
        }

        if (hotspots.length >= 8) break;
      }
      if (hotspots.length >= 8) break;
    }

    return OpticalFrameStats(
      meanLuma: meanLuma,
      roiMeanLuma: roiMean,
      roiPeakLuma: roiPeak,
      contrastRatio: contrast,
      hotspotCount: hotspots.length,
      purpleHotspotCount: purpleHotspots,
      hotspots: List.unmodifiable(hotspots),
    );
  }

  /// Analyzes a BGRA8888 frame (iOS / software fallback) using Rec.601 luminance.
  static OpticalFrameStats analyzeBgra8888({
    required int width,
    required int height,
    required Uint8List bytes,
    required int rowStride,
  }) {
    if (width <= 0 || height <= 0 || bytes.isEmpty || rowStride <= 0) {
      return const OpticalFrameStats(
        meanLuma: 0,
        roiMeanLuma: 0,
        roiPeakLuma: 0,
        contrastRatio: 1.0,
        hotspotCount: 0,
        purpleHotspotCount: 0,
        hotspots: [],
      );
    }

    final Uint8List yBuf = Uint8List(width * height);
    final Uint8List uBuf = Uint8List((width ~/ 2 + 1) * (height ~/ 2 + 1));
    final Uint8List vBuf = Uint8List((width ~/ 2 + 1) * (height ~/ 2 + 1));
    final int uvStride = width ~/ 2 + 1;

    for (int y = 0; y < height; y++) {
      final int rowBase = y * rowStride;
      for (int x = 0; x < width; x++) {
        final int p = rowBase + (x * 4);
        if (p + 2 >= bytes.length) break;
        final int b = bytes[p];
        final int g = bytes[p + 1];
        final int r = bytes[p + 2];
        final int luma = ((77 * r + 150 * g + 29 * b) >> 8).clamp(0, 255);
        yBuf[y * width + x] = luma;

        if ((y & 1) == 0 && (x & 1) == 0) {
          final int uvIdx = (y >> 1) * uvStride + (x >> 1);
          if (uvIdx < uBuf.length) {
            uBuf[uvIdx] = (128 + ((-43 * r - 85 * g + 128 * b) >> 8)).clamp(0, 255);
            vBuf[uvIdx] = (128 + ((128 * r - 107 * g - 21 * b) >> 8)).clamp(0, 255);
          }
        }
      }
    }

    return analyzeYuv420(
      width: width,
      height: height,
      yBytes: yBuf,
      yRowStride: width,
      uBytes: uBuf,
      vBytes: vBuf,
      uvRowStride: uvStride,
      uvPixelStride: 1,
    );
  }
}

/// Aggregates frame stats across a live visual inspection session.
class OpticalTemporalTracker {
  int _framesAnalyzed = 0;
  int _glintFrames = 0;
  int _irCandidateFrames = 0;
  int _peakLumaObserved = 0;
  int _maxHotspotsObserved = 0;
  double _lastAmbientLuma = 0;
  double _maxContrastRatio = 1.0;
  int _pulseToggleCount = 0;
  bool? _prevFrameHadHotspot;

  int get framesAnalyzed => _framesAnalyzed;
  int get glintFrames => _glintFrames;
  int get irCandidateFrames => _irCandidateFrames;
  int get peakLumaObserved => _peakLumaObserved;
  int get maxHotspotsObserved => _maxHotspotsObserved;
  double get lastAmbientLuma => _lastAmbientLuma;
  double get maxContrastRatio => _maxContrastRatio;
  int get pulseToggleCount => _pulseToggleCount;

  void recordFrame(OpticalFrameStats stats) {
    _framesAnalyzed++;
    _lastAmbientLuma = stats.meanLuma;
    if (stats.roiPeakLuma > _peakLumaObserved) {
      _peakLumaObserved = stats.roiPeakLuma;
    }
    if (stats.hotspotCount > _maxHotspotsObserved) {
      _maxHotspotsObserved = stats.hotspotCount;
    }
    if (stats.contrastRatio > _maxContrastRatio) {
      _maxContrastRatio = stats.contrastRatio;
    }
    if (stats.hasConcentratedGlint) {
      _glintFrames++;
    }
    if (stats.hasIrCandidate) {
      _irCandidateFrames++;
    }

    final bool currentHasHotspot = stats.hotspotCount > 0;
    if (_prevFrameHadHotspot != null &&
        _prevFrameHadHotspot != currentHasHotspot) {
      _pulseToggleCount++;
    }
    _prevFrameHadHotspot = currentHasHotspot;
  }

  void reset() {
    _framesAnalyzed = 0;
    _glintFrames = 0;
    _irCandidateFrames = 0;
    _peakLumaObserved = 0;
    _maxHotspotsObserved = 0;
    _lastAmbientLuma = 0;
    _maxContrastRatio = 1.0;
    _pulseToggleCount = 0;
    _prevFrameHadHotspot = null;
  }

  Map<String, String> toReadingsMap({
    required bool isInfrared,
    required bool torchOn,
  }) {
    return {
      'framesAnalyzed': '$_framesAnalyzed',
      'ambientLuma': _lastAmbientLuma.toStringAsFixed(0),
      'peakLuma': '$_peakLumaObserved',
      'maxContrast': _maxContrastRatio.toStringAsFixed(2),
      'hotspotClusters': '$_maxHotspotsObserved',
      if (!isInfrared) 'torchActive': torchOn ? 'Yes' : 'No',
      if (!isInfrared) 'glintFrames': '$_glintFrames',
      if (isInfrared) 'irCandidateFrames': '$_irCandidateFrames',
      if (isInfrared) 'irPulseTransitions': '$_pulseToggleCount',
    };
  }
}
