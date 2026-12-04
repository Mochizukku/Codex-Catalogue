import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import '../../../core/media/codex_image_processor.dart';
import '../../../core/theme/codex_theme.dart';
import '../../../core/theme/codex_tokens.dart';
import '../../../widgets/codex_components.dart';

enum _CropAspectPreset {
  free('Free', null),
  classic('4:3', 4 / 3),
  widescreen('16:9', 16 / 9),
  square('1:1', 1.0);

  const _CropAspectPreset(this.label, this.ratio);
  final String label;
  final double? ratio;
}

enum _DragHandle { none, topLeft, topRight, bottomLeft, bottomRight, move }

/// Lets the author crop and optimize a relic illustration before attaching it.
Future<PreparedCodexImage?> showRelicCropDialog(
  BuildContext context, {
  required Uint8List rawBytes,
  ui.Image? preDecodedImage,
  Future<PreparedCodexImage> Function(
    Uint8List rawBytes, {
    Rect? normalizedCropRect,
  })? prepareImage,
}) => showDialog<PreparedCodexImage>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _RelicCropDialog(
    rawBytes: rawBytes,
    preDecodedImage: preDecodedImage,
    prepareImage: prepareImage,
  ),
);

class _RelicCropDialog extends StatefulWidget {
  const _RelicCropDialog({
    required this.rawBytes,
    this.preDecodedImage,
    this.prepareImage,
  });

  final Uint8List rawBytes;
  final ui.Image? preDecodedImage;
  final Future<PreparedCodexImage> Function(
    Uint8List rawBytes, {
    Rect? normalizedCropRect,
  })? prepareImage;

  @override
  State<_RelicCropDialog> createState() => _RelicCropDialogState();
}

class _RelicCropDialogState extends State<_RelicCropDialog> {
  ui.Image? _image;
  String? _error;
  bool _saving = false;
  _CropAspectPreset _preset = _CropAspectPreset.free;
  Rect _cropNorm = const Rect.fromLTWH(0, 0, 1, 1);

  _DragHandle _activeHandle = _DragHandle.none;
  Rect _dragStartNorm = Rect.zero;
  Offset _dragStartLocal = Offset.zero;
  Rect _lastImageRect = Rect.zero;
  late final bool _isGif = CodexImageProcessor.isGif(widget.rawBytes);

  static const double _minCropFraction = 0.14;

  @override
  void initState() {
    super.initState();
    if (widget.preDecodedImage != null) {
      _image = widget.preDecodedImage;
    } else {
      _decode();
    }
  }

  Future<void> _decode() async {
    try {
      final img = await CodexImageProcessor.decodeUiImage(widget.rawBytes);
      if (!mounted) {
        img.dispose();
        return;
      }
      setState(() => _image = img);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Unable to read image file: $e');
    }
  }

  @override
  void dispose() {
    if (widget.preDecodedImage == null) {
      _image?.dispose();
    }
    super.dispose();
  }

  void _selectPreset(_CropAspectPreset preset) {
    final img = _image;
    setState(() {
      _preset = preset;
      _error = null;
      if (preset.ratio == null || img == null) {
        if (preset == _CropAspectPreset.free) {
          _cropNorm = const Rect.fromLTWH(0, 0, 1, 1);
        }
        return;
      }
      final srcAspect = img.width / img.height;
      final targetAspect = preset.ratio!;
      double wNorm = 1.0;
      double hNorm = 1.0;
      if (srcAspect > targetAspect) {
        wNorm = (targetAspect / srcAspect).clamp(_minCropFraction, 1.0);
      } else {
        hNorm = (srcAspect / targetAspect).clamp(_minCropFraction, 1.0);
      }
      _cropNorm = Rect.fromLTWH(
        (1.0 - wNorm) / 2,
        (1.0 - hNorm) / 2,
        wNorm,
        hNorm,
      );
    });
  }

  Rect _computeFittedImageRect(Size boxSize, ui.Image img) {
    if (boxSize.width <= 0 || boxSize.height <= 0) return Rect.zero;
    final imgAspect = img.width / img.height;
    final boxAspect = boxSize.width / boxSize.height;
    double w;
    double h;
    if (boxAspect > imgAspect) {
      h = boxSize.height;
      w = h * imgAspect;
    } else {
      w = boxSize.width;
      h = w / imgAspect;
    }
    return Rect.fromCenter(
      center: Offset(boxSize.width / 2, boxSize.height / 2),
      width: w,
      height: h,
    );
  }

  _DragHandle _hitTestHandle(Offset local, Rect cropPx) {
    const hitRadius = 24.0;
    if ((local - cropPx.topLeft).distance <= hitRadius) {
      return _DragHandle.topLeft;
    }
    if ((local - cropPx.topRight).distance <= hitRadius) {
      return _DragHandle.topRight;
    }
    if ((local - cropPx.bottomLeft).distance <= hitRadius) {
      return _DragHandle.bottomLeft;
    }
    if ((local - cropPx.bottomRight).distance <= hitRadius) {
      return _DragHandle.bottomRight;
    }
    if (cropPx.contains(local)) {
      return _DragHandle.move;
    }
    return _DragHandle.none;
  }

  void _onPanStart(DragStartDetails details) {
    if (_image == null || _lastImageRect.isEmpty) return;
    final cropPx = Rect.fromLTRB(
      _lastImageRect.left + _cropNorm.left * _lastImageRect.width,
      _lastImageRect.top + _cropNorm.top * _lastImageRect.height,
      _lastImageRect.left + _cropNorm.right * _lastImageRect.width,
      _lastImageRect.top + _cropNorm.bottom * _lastImageRect.height,
    );
    _activeHandle = _hitTestHandle(details.localPosition, cropPx);
    _dragStartNorm = _cropNorm;
    _dragStartLocal = details.localPosition;
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_activeHandle == _DragHandle.none ||
        _lastImageRect.isEmpty ||
        _image == null) {
      return;
    }
    final dx = (details.localPosition.dx - _dragStartLocal.dx) / _lastImageRect.width;
    final dy = (details.localPosition.dy - _dragStartLocal.dy) / _lastImageRect.height;

    if (_activeHandle == _DragHandle.move) {
      final w = _dragStartNorm.width;
      final h = _dragStartNorm.height;
      final nextLeft = (_dragStartNorm.left + dx).clamp(0.0, 1.0 - w);
      final nextTop = (_dragStartNorm.top + dy).clamp(0.0, 1.0 - h);
      setState(() => _cropNorm = Rect.fromLTWH(nextLeft, nextTop, w, h));
      return;
    }

    var l = _dragStartNorm.left;
    var t = _dragStartNorm.top;
    var r = _dragStartNorm.right;
    var b = _dragStartNorm.bottom;

    switch (_activeHandle) {
      case _DragHandle.topLeft:
        l = (l + dx).clamp(0.0, r - _minCropFraction);
        t = (t + dy).clamp(0.0, b - _minCropFraction);
      case _DragHandle.topRight:
        r = (r + dx).clamp(l + _minCropFraction, 1.0);
        t = (t + dy).clamp(0.0, b - _minCropFraction);
      case _DragHandle.bottomLeft:
        l = (l + dx).clamp(0.0, r - _minCropFraction);
        b = (b + dy).clamp(t + _minCropFraction, 1.0);
      case _DragHandle.bottomRight:
        r = (r + dx).clamp(l + _minCropFraction, 1.0);
        b = (b + dy).clamp(t + _minCropFraction, 1.0);
      case _DragHandle.move || _DragHandle.none:
        break;
    }

    final targetAspect = _preset.ratio;
    if (targetAspect != null) {
      final imgAspect = _image!.width / _image!.height;
      // wNorm / hNorm must equal targetAspect / imgAspect.
      final normRatio = targetAspect / imgAspect;
      var w = r - l;
      var h = b - t;
      if (w / h > normRatio) {
        w = h * normRatio;
      } else {
        h = w / normRatio;
      }
      w = math.max(w, _minCropFraction);
      h = w / normRatio;
      if (_activeHandle == _DragHandle.topLeft ||
          _activeHandle == _DragHandle.bottomLeft) {
        l = (r - w).clamp(0.0, r - _minCropFraction);
      } else {
        r = (l + w).clamp(l + _minCropFraction, 1.0);
      }
      if (_activeHandle == _DragHandle.topLeft ||
          _activeHandle == _DragHandle.topRight) {
        t = (b - h).clamp(0.0, b - _minCropFraction);
      } else {
        b = (t + h).clamp(t + _minCropFraction, 1.0);
      }
    }

    setState(() => _cropNorm = Rect.fromLTRB(l, t, r, b));
  }

  Future<void> _apply() async {
    if (_saving || _image == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final preparer =
          widget.prepareImage ??
          ((bytes, {normalizedCropRect}) =>
              CodexImageProcessor.prepareForStorage(
                bytes,
                normalizedCropRect: normalizedCropRect,
              ));
      final prepared = await preparer(
        widget.rawBytes,
        normalizedCropRect: _cropNorm,
      );
      if (!mounted) return;
      Navigator.of(context).pop(prepared);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('FormatException: ', '');
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final img = _image;
    final cropSummary = img == null
        ? 'Decoding image...'
        : () {
            final cropRect = CodexImageProcessor.computeCropRect(
              Size(img.width.toDouble(), img.height.toDouble()),
              _cropNorm,
            );
            final scaled = CodexImageProcessor.computeScaledSize(
              cropRect.size,
              CodexImageProcessor.maxDimension,
            );
            return '${scaled.width.round()}×${scaled.height.round()}px · auto-fit ≤${CodexImageProcessor.formatByteSize(CodexImageProcessor.maxStoredBytes)}';
          }();

    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: p.accent.withValues(alpha: 0.65)),
      ),
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Crop & Resize Relic Illustration',
                          style: CodexTypography.button(p.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isGif
                              ? 'GIF detected · Keep Free (Full) to animate (≤${CodexImageProcessor.formatByteSize(CodexImageProcessor.hardCeilingBytes)}), or crop to save a static PNG.'
                              : 'Drag corners to crop or move inside frame · $cropSummary',
                          style: CodexTypography.metadata(p.textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: _saving ? null : () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, color: p.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              IgnorePointer(
                ignoring: _saving,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final preset in _CropAspectPreset.values) ...[
                        CodexChip(
                          label: preset.label,
                          selected: _preset == preset,
                          onTap: () => _selectPreset(preset),
                        ),
                        const SizedBox(width: 6),
                      ],
                      CodexIconPillButton(
                        label: 'Reset',
                        onTap: () => _selectPreset(_CropAspectPreset.free),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: p.background,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: p.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: img == null
                      ? Center(
                          child: _error != null
                              ? Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text(
                                    _error!,
                                    textAlign: TextAlign.center,
                                    style: CodexTypography.body(p.danger),
                                  ),
                                )
                              : CircularProgressIndicator(color: p.accent),
                        )
                      : LayoutBuilder(
                          builder: (_, constraints) {
                            final boxSize = constraints.biggest;
                            final imgRect = _computeFittedImageRect(
                              boxSize,
                              img,
                            );
                            _lastImageRect = imgRect;
                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onPanStart: _saving ? null : _onPanStart,
                              onPanUpdate: _saving ? null : _onPanUpdate,
                              onPanEnd: (_) =>
                                  _activeHandle = _DragHandle.none,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Positioned.fromRect(
                                    rect: imgRect,
                                    child: _isGif &&
                                            widget.preDecodedImage == null
                                        ? Image.memory(
                                            widget.rawBytes,
                                            fit: BoxFit.fill,
                                            errorBuilder: (_, _, _) => RawImage(
                                              image: img,
                                              fit: BoxFit.fill,
                                            ),
                                          )
                                        : RawImage(
                                            image: img,
                                            fit: BoxFit.fill,
                                          ),
                                  ),
                                  CustomPaint(
                                    painter: _CropOverlayPainter(
                                      imageRect: imgRect,
                                      cropNorm: _cropNorm,
                                      accent: p.accent,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ),
              if (_error != null && img != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: CodexTypography.metadata(p.danger)),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: CodexButton(
                      label: 'Cancel',
                      filled: false,
                      onTap: _saving ? null : () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CodexButton(
                      label: _saving ? 'Optimizing...' : 'Apply & Save',
                      onTap: (img == null || _saving) ? null : _apply,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CropOverlayPainter extends CustomPainter {
  const _CropOverlayPainter({
    required this.imageRect,
    required this.cropNorm,
    required this.accent,
  });

  final Rect imageRect;
  final Rect cropNorm;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    if (imageRect.isEmpty) return;
    final cropPx = Rect.fromLTRB(
      imageRect.left + cropNorm.left * imageRect.width,
      imageRect.top + cropNorm.top * imageRect.height,
      imageRect.left + cropNorm.right * imageRect.width,
      imageRect.top + cropNorm.bottom * imageRect.height,
    );

    // Dim area outside the crop frame
    final scrimPath = Path()
      ..addRect(Offset.zero & size)
      ..addRect(cropPx)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      scrimPath,
      Paint()..color = const Color(0x99000000),
    );

    // Crisp crop border
    canvas.drawRect(
      cropPx,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    // Subtle rule-of-thirds guides
    final guidePaint = Paint()
      ..color = const Color(0x55FFFFFF)
      ..strokeWidth = 1;
    for (var i = 1; i <= 2; i++) {
      final gx = cropPx.left + cropPx.width * (i / 3);
      final gy = cropPx.top + cropPx.height * (i / 3);
      canvas.drawLine(
        Offset(gx, cropPx.top),
        Offset(gx, cropPx.bottom),
        guidePaint,
      );
      canvas.drawLine(
        Offset(cropPx.left, gy),
        Offset(cropPx.right, gy),
        guidePaint,
      );
    }

    // Corner handles
    final handlePaint = Paint()..color = accent;
    const handleSize = 10.0;
    for (final corner in [
      cropPx.topLeft,
      cropPx.topRight,
      cropPx.bottomLeft,
      cropPx.bottomRight,
    ]) {
      canvas.drawRect(
        Rect.fromCenter(center: corner, width: handleSize, height: handleSize),
        handlePaint,
      );
    }
  }

  @override
  bool shouldRepaint(_CropOverlayPainter oldDelegate) =>
      oldDelegate.imageRect != imageRect ||
      oldDelegate.cropNorm != cropNorm ||
      oldDelegate.accent != accent;
}
