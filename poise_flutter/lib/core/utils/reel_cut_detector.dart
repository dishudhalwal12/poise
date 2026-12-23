import 'dart:typed_data';

/// Represents one visual shot/cut segment in a Reel Shot-List timeline.
class ReelCutSegment {
  const ReelCutSegment({
    required this.index,
    required this.start,
    required this.end,
    required this.isDetectedCut,
  });

  final int index;
  final Duration start;
  final Duration end;
  final bool isDetectedCut;

  Duration get duration => end - start;
}

/// A sampled frame signature used by [ReelCutDetector].
class SampledFrameSignature {
  const SampledFrameSignature({
    required this.timestamp,
    required this.lumaBins,
  });

  final Duration timestamp;

  /// Normalized 16-bin grayscale luminance histogram summing to ~1.0.
  final List<double> lumaBins;
}

/// Pure-Dart visual cut detector and segment timing engine for Reel Shot-Lists.
///
/// Detects sharp scene transitions using histogram L1 difference, enforces
/// minimum cut spacing, caps shot lists to 3–4 shots, and gracefully falls back
/// to evenly spaced segments for short (< 3s) or single-take videos.
class ReelCutDetector {
  ReelCutDetector._();

  static const int defaultBinCount = 16;
  static const int minSegments = 3;
  static const int maxSegments = 4;

  /// Computes a normalized grayscale histogram from raw RGB/RGBA/luma bytes.
  static List<double> computeLumaHistogram(
    Uint8List bytes, {
    int binCount = defaultBinCount,
    int stride = 16,
  }) {
    final bins = List<double>.filled(binCount, 0.0);
    if (bytes.isEmpty || binCount <= 0) return bins;

    final safeStride = stride < 1 ? 1 : stride;
    var count = 0;
    for (var i = 0; i < bytes.length; i += safeStride) {
      final value = bytes[i];
      final bin = ((value * binCount) ~/ 256).clamp(0, binCount - 1);
      bins[bin] += 1.0;
      count++;
    }

    if (count > 0) {
      for (var i = 0; i < binCount; i++) {
        bins[i] /= count;
      }
    }
    return bins;
  }

  /// Normalized 1D Earth-Mover (Wasserstein-1 / CDF) histogram distance
  /// (`0.0` = identical, `1.0` = black vs. white).
  ///
  /// Unlike raw L1 bin difference, CDF distance is immune to small brightness
  /// shifts crossing a histogram bin boundary (e.g. luma 15 → 18).
  static double histogramDifference(List<double> a, List<double> b) {
    final length = a.length < b.length ? a.length : b.length;
    if (length == 0) return 0;

    var cdfA = 0.0;
    var cdfB = 0.0;
    var totalDiff = 0.0;
    for (var i = 0; i < length; i++) {
      final av = a[i].isFinite ? a[i] : 0.0;
      final bv = b[i].isFinite ? b[i] : 0.0;
      cdfA += av;
      cdfB += bv;
      totalDiff += (cdfA - cdfB).abs();
    }
    final normalized = totalDiff / length;
    return normalized.isFinite ? normalized.clamp(0.0, 1.0) : 0.0;
  }

  /// Builds ordered, gapless [ReelCutSegment]s covering `0..totalDuration`.
  ///
  /// - If [totalDuration] <= 0, returns an empty list.
  /// - If [totalDuration] < 3 seconds or fewer than 2 sharp cuts are found,
  ///   cleanly falls back to evenly spaced segments.
  static List<ReelCutSegment> detectSegments({
    required Duration totalDuration,
    required List<SampledFrameSignature> samples,
    double cutThreshold = 0.35,
    int targetMaxSegments = maxSegments,
    Duration minSegmentDuration = const Duration(milliseconds: 500),
  }) {
    if (totalDuration <= Duration.zero) {
      return const [];
    }

    final safeMax = targetMaxSegments.clamp(minSegments, maxSegments);

    // Short video (< 3s): always fall back cleanly to evenly spaced cuts.
    if (totalDuration < const Duration(seconds: 3) || samples.length < 2) {
      return _evenlySpaced(totalDuration, safeMax);
    }

    final sorted = [...samples]
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    // Collect candidate cut scores between consecutive samples.
    final candidates = <_ScoredCut>[];
    for (var i = 1; i < sorted.length; i++) {
      final ts = sorted[i].timestamp;
      if (ts <= minSegmentDuration ||
          ts >= totalDuration - minSegmentDuration) {
        continue;
      }
      final score = histogramDifference(
        sorted[i - 1].lumaBins,
        sorted[i].lumaBins,
      );
      if (score >= cutThreshold) {
        candidates.add(_ScoredCut(timestamp: ts, score: score));
      }
    }

    if (candidates.isEmpty) {
      return _evenlySpaced(totalDuration, safeMax);
    }

    // Pick strongest cuts while honoring minSegmentDuration spacing.
    candidates.sort((a, b) => b.score.compareTo(a.score));
    final selectedCuts = <Duration>[];
    final maxInteriorCuts = safeMax - 1;

    for (final candidate in candidates) {
      if (selectedCuts.length >= maxInteriorCuts) break;
      final tooClose = selectedCuts.any(
        (existing) =>
            (existing - candidate.timestamp).abs() < minSegmentDuration,
      );
      if (!tooClose) {
        selectedCuts.add(candidate.timestamp);
      }
    }

    if (selectedCuts.isEmpty) {
      return _evenlySpaced(totalDuration, safeMax);
    }

    selectedCuts.sort();
    final boundaries = <Duration>[
      Duration.zero,
      ...selectedCuts,
      totalDuration,
    ];

    final segments = <ReelCutSegment>[];
    for (var i = 0; i < boundaries.length - 1; i++) {
      segments.add(
        ReelCutSegment(
          index: i,
          start: boundaries[i],
          end: boundaries[i + 1],
          isDetectedCut: true,
        ),
      );
    }
    return segments;
  }

  /// Resolves which segment index is active at [position] for drift-free
  /// playback synced to an audio/video timeline.
  static int segmentIndexAt(
    List<ReelCutSegment> segments,
    Duration position,
  ) {
    if (segments.isEmpty) return 0;
    if (position <= Duration.zero) return 0;
    for (var i = 0; i < segments.length; i++) {
      if (position < segments[i].end) return i;
    }
    return segments.length - 1;
  }

  static List<ReelCutSegment> _evenlySpaced(
    Duration totalDuration,
    int count,
  ) {
    final safeCount = count < 1 ? 1 : count;
    final totalMs = totalDuration.inMilliseconds;
    final segments = <ReelCutSegment>[];

    for (var i = 0; i < safeCount; i++) {
      final startMs = (totalMs * i) ~/ safeCount;
      final endMs = (i == safeCount - 1)
          ? totalMs
          : (totalMs * (i + 1)) ~/ safeCount;
      segments.add(
        ReelCutSegment(
          index: i,
          start: Duration(milliseconds: startMs),
          end: Duration(milliseconds: endMs),
          isDetectedCut: false,
        ),
      );
    }
    return segments;
  }
}

class _ScoredCut {
  const _ScoredCut({required this.timestamp, required this.score});

  final Duration timestamp;
  final double score;
}
