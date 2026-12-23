import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:poise/core/utils/reel_cut_detector.dart';

void main() {
  SampledFrameSignature makeFrame(int seconds, int brightness) {
    final bytes = Uint8List.fromList(List.filled(64, brightness));
    return SampledFrameSignature(
      timestamp: Duration(seconds: seconds),
      lumaBins: ReelCutDetector.computeLumaHistogram(bytes, stride: 1),
    );
  }

  group('ReelCutDetector', () {
    test('detects sharp visual cuts and builds gapless ordered segments', () {
      final samples = <SampledFrameSignature>[
        makeFrame(0, 15),
        makeFrame(1, 18),
        makeFrame(2, 220), // sharp cut #1
        makeFrame(3, 215),
        makeFrame(4, 30), // sharp cut #2
        makeFrame(5, 35),
      ];

      final segments = ReelCutDetector.detectSegments(
        totalDuration: const Duration(seconds: 6),
        samples: samples,
        cutThreshold: 0.45,
        targetMaxSegments: 4,
      );

      expect(segments.length, 3);
      expect(segments.every((s) => s.isDetectedCut), isTrue);
      expect(segments.first.start, Duration.zero);
      expect(segments[0].end, const Duration(seconds: 2));
      expect(segments[1].start, const Duration(seconds: 2));
      expect(segments[1].end, const Duration(seconds: 4));
      expect(segments[2].start, const Duration(seconds: 4));
      expect(segments[2].end, const Duration(seconds: 6));
    });

    test('falls back to evenly spaced segments for short videos (< 3s)', () {
      final samples = <SampledFrameSignature>[
        makeFrame(0, 10),
        makeFrame(1, 240),
      ];

      final segments = ReelCutDetector.detectSegments(
        totalDuration: const Duration(milliseconds: 2400),
        samples: samples,
        targetMaxSegments: 3,
      );

      expect(segments.length, 3);
      expect(segments.every((s) => !s.isDetectedCut), isTrue);
      expect(segments[0].duration, const Duration(milliseconds: 800));
      expect(segments[1].duration, const Duration(milliseconds: 800));
      expect(segments[2].duration, const Duration(milliseconds: 800));
      expect(segments.last.end, const Duration(milliseconds: 2400));
    });

    test(
      'falls back to evenly spaced segments when there are zero sharp cuts',
      () {
        final samples = <SampledFrameSignature>[
          makeFrame(0, 100),
          makeFrame(2, 102),
          makeFrame(4, 101),
          makeFrame(6, 103),
        ];

        final segments = ReelCutDetector.detectSegments(
          totalDuration: const Duration(seconds: 8),
          samples: samples,
          cutThreshold: 0.45,
          targetMaxSegments: 4,
        );

        expect(segments.length, 4);
        expect(segments.every((s) => !s.isDetectedCut), isTrue);
        expect(segments[0].end, const Duration(seconds: 2));
        expect(segments[1].end, const Duration(seconds: 4));
        expect(segments[2].end, const Duration(seconds: 6));
        expect(segments[3].end, const Duration(seconds: 8));
      },
    );

    test('returns empty list for zero duration video', () {
      final segments = ReelCutDetector.detectSegments(
        totalDuration: Duration.zero,
        samples: const [],
      );
      expect(segments, isEmpty);
    });

    test('segmentIndexAt aligns playback position to exact segment', () {
      final segments = ReelCutDetector.detectSegments(
        totalDuration: const Duration(seconds: 6),
        samples: [
          makeFrame(0, 10),
          makeFrame(2, 230),
          makeFrame(4, 10),
        ],
      );

      expect(ReelCutDetector.segmentIndexAt(segments, Duration.zero), 0);
      expect(
        ReelCutDetector.segmentIndexAt(
          segments,
          const Duration(milliseconds: 1999),
        ),
        0,
      );
      expect(
        ReelCutDetector.segmentIndexAt(segments, const Duration(seconds: 2)),
        1,
      );
      expect(
        ReelCutDetector.segmentIndexAt(segments, const Duration(seconds: 4)),
        2,
      );
      expect(
        ReelCutDetector.segmentIndexAt(segments, const Duration(seconds: 99)),
        2,
      );
    });
  });
}
