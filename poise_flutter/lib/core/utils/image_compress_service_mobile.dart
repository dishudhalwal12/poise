import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';

/// Native Android/iOS WebP image compressor for fast Serverpod uploads.
class ImageCompressService {
  static Future<Uint8List> compressToWebp(
    Uint8List inputBytes, {
    int quality = 75,
    int maxWidth = 1080,
  }) async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return inputBytes;
    }

    try {
      final compressed = await FlutterImageCompress.compressWithList(
        inputBytes,
        minWidth: maxWidth,
        quality: quality,
        format: CompressFormat.webp,
      );
      return compressed.isNotEmpty ? compressed : inputBytes;
    } catch (_) {
      return inputBytes;
    }
  }
}
