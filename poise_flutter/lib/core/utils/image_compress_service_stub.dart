import 'dart:typed_data';

/// Web fallback: returns original bytes untouched when native WebP compression
/// is unavailable.
class ImageCompressService {
  static Future<Uint8List> compressToWebp(
    Uint8List inputBytes, {
    int quality = 75,
    int maxWidth = 1080,
  }) async {
    return inputBytes;
  }
}
