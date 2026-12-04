import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';

/// Processed relic image ready for Firestore staging and GitHub storage.
class PreparedCodexImage {
  const PreparedCodexImage({
    required this.bytes,
    required this.width,
    required this.height,
    required this.extension,
  });

  final Uint8List bytes;
  final int width;
  final int height;
  final String extension;

  int get byteLength => bytes.lengthInBytes;
}

/// Crops, downscales, and enforces reasonable storage limits for Relic images.
abstract final class CodexImageProcessor {
  /// Binary cap per relic illustration (~360 KB raw -> ~480 KB base64,
  /// safely below Firestore's 1 MiB document ceiling and light on GitHub).
  static const int maxStoredBytes = 360 * 1024;

  /// Hard ceiling even after downscaling fallback.
  static const int hardCeilingBytes = 600 * 1024;

  /// Maximum width or height stored for any relic illustration.
  static const int maxDimension = 1024;

  /// Detects binary container format from magic bytes.
  static String detectExtension(Uint8List bytes) {
    if (bytes.length >= 6 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38 &&
        (bytes[4] == 0x37 || bytes[4] == 0x39) &&
        bytes[5] == 0x61) {
      return 'gif';
    }
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'webp';
    }
    return 'jpg';
  }

  static bool isGif(Uint8List bytes) => detectExtension(bytes) == 'gif';

  static String formatByteSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = (bytes / 1024).round();
    return '$kb KB';
  }

  /// Clamps a normalized (0..1) crop rectangle into source pixel bounds.
  static Rect computeCropRect(Size sourceSize, Rect normalizedCropRect) {
    final l = normalizedCropRect.left.clamp(0.0, 1.0);
    final t = normalizedCropRect.top.clamp(0.0, 1.0);
    final r = normalizedCropRect.right.clamp(0.0, 1.0);
    final b = normalizedCropRect.bottom.clamp(0.0, 1.0);

    final leftPx = (l * sourceSize.width).floorToDouble().clamp(
      0.0,
      sourceSize.width - 1,
    );
    final topPx = (t * sourceSize.height).floorToDouble().clamp(
      0.0,
      sourceSize.height - 1,
    );
    final rightPx = (r * sourceSize.width).ceilToDouble().clamp(
      leftPx + 1,
      sourceSize.width,
    );
    final bottomPx = (b * sourceSize.height).ceilToDouble().clamp(
      topPx + 1,
      sourceSize.height,
    );
    return Rect.fromLTRB(leftPx, topPx, rightPx, bottomPx);
  }

  /// Scales [src] proportionally so neither edge exceeds [maxEdge].
  static Size computeScaledSize(Size src, int maxEdge) {
    if (src.width <= 0 || src.height <= 0) {
      return const Size(1, 1);
    }
    final longest = src.width > src.height ? src.width : src.height;
    if (longest <= maxEdge) {
      return Size(
        src.width.roundToDouble().clamp(1, maxEdge.toDouble()),
        src.height.roundToDouble().clamp(1, maxEdge.toDouble()),
      );
    }
    final scale = maxEdge / longest;
    return Size(
      (src.width * scale).roundToDouble().clamp(1, maxEdge.toDouble()),
      (src.height * scale).roundToDouble().clamp(1, maxEdge.toDouble()),
    );
  }

  static Future<ui.Image> decodeUiImage(Uint8List rawBytes) async {
    final codec = await ui.instantiateImageCodec(rawBytes);
    try {
      final frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  }

  static bool _isFullFrame(Rect? normalized) {
    if (normalized == null) return true;
    return normalized.left <= 0.005 &&
        normalized.top <= 0.005 &&
        normalized.right >= 0.995 &&
        normalized.bottom >= 0.995;
  }

  /// Crops (when [normalizedCropRect] is set) and downscales until the stored
  /// payload fits within [maxBytes].
  static Future<PreparedCodexImage> prepareForStorage(
    Uint8List rawBytes, {
    Rect? normalizedCropRect,
    int maxBytes = maxStoredBytes,
    int targetMaxDimension = maxDimension,
  }) async {
    final decoded = await decodeUiImage(rawBytes);
    try {
      final srcSize = Size(
        decoded.width.toDouble(),
        decoded.height.toDouble(),
      );
      final fullFrame = _isFullFrame(normalizedCropRect);
      final detectedExt = detectExtension(rawBytes);

      // Preserve animated GIF streams intact when kept full-frame within ceiling.
      if (detectedExt == 'gif' && fullFrame) {
        if (rawBytes.lengthInBytes > hardCeilingBytes) {
          throw FormatException(
            'GIF exceeds the ${formatByteSize(hardCeilingBytes)} storage limit. '
            'Use a smaller GIF or crop to extract a static frame.',
          );
        }
        return PreparedCodexImage(
          bytes: rawBytes,
          width: decoded.width,
          height: decoded.height,
          extension: 'gif',
        );
      }

      if (fullFrame &&
          decoded.width <= targetMaxDimension &&
          decoded.height <= targetMaxDimension &&
          rawBytes.lengthInBytes <= maxBytes) {
        return PreparedCodexImage(
          bytes: rawBytes,
          width: decoded.width,
          height: decoded.height,
          extension: detectedExt,
        );
      }

      final srcRect = fullFrame
          ? Offset.zero & srcSize
          : computeCropRect(srcSize, normalizedCropRect!);

      final candidates = <int>{
        targetMaxDimension,
        840,
        680,
        540,
        420,
        320,
      }.where((d) => d <= targetMaxDimension).toList()
        ..sort((a, b) => b.compareTo(a));

      PreparedCodexImage? smallest;
      for (final edge in candidates) {
        final targetSize = computeScaledSize(srcRect.size, edge);
        final pngBytes = await _renderCroppedPng(decoded, srcRect, targetSize);
        final prepared = PreparedCodexImage(
          bytes: pngBytes,
          width: targetSize.width.round(),
          height: targetSize.height.round(),
          extension: 'png',
        );
        if (smallest == null || prepared.byteLength < smallest.byteLength) {
          smallest = prepared;
        }
        if (prepared.byteLength <= maxBytes) {
          return prepared;
        }
      }

      if (smallest != null && smallest.byteLength <= hardCeilingBytes) {
        return smallest;
      }

      throw FormatException(
        'Image exceeds the ${formatByteSize(hardCeilingBytes)} storage limit '
        'even after resizing. Crop tighter or pick a smaller image.',
      );
    } finally {
      decoded.dispose();
    }
  }

  static Future<Uint8List> _renderCroppedPng(
    ui.Image source,
    Rect srcRect,
    Size targetSize,
  ) async {
    final w = targetSize.width.round();
    final h = targetSize.height.round();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()..filterQuality = FilterQuality.high;
    canvas.drawImageRect(
      source,
      srcRect,
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      paint,
    );
    final picture = recorder.endRecording();
    ui.Image? outImage;
    try {
      outImage = await picture.toImage(w, h);
      final byteData = await outImage.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (byteData == null) {
        throw const FormatException('Unable to encode cropped image.');
      }
      return byteData.buffer.asUint8List();
    } finally {
      picture.dispose();
      outImage?.dispose();
    }
  }
}
