// Internal geometry is specified in standard portrait render pixels.
// ignore_for_file: public_member_api_docs

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

part 'cutout_profiles.dart';

// Allow for arithmetic roundoff when a projected edge is integral.
int _ceilPixel(double v) => (v - 1e-9).ceil();
int _floorPixel(double v) => (v + 1e-9).floor();

/// Horizontal intervals [left, right) on consecutive rows of a reference mask.
class PixelRows {
  const PixelRows(this.top, this.rows);

  final int top;
  final List<(int, int)> rows;
  int get bottom => top + rows.length;

  /// Intersection across every source row touched by a render pixel.
  (int, int)? span(int first, int end) {
    if (first < top || end > bottom || end <= first) return null;
    var (left, right) = rows[first - top];
    for (var y = first + 1; y < end; y++) {
      final row = rows[y - top];
      left = math.max(left, row.$1);
      right = math.min(right, row.$2);
    }
    return (left, right);
  }
}

/// Opaque rows in native panel pixels. Shared island profiles are centered
/// on the actual device, which can be wider than the reference capture.
class DisplayMask {
  const DisplayMask(this.size, this.mask, {this.offsetX = 0});
  final Size size;
  final double offsetX;
  final PixelRows mask;

  (int, int)? safeSpan(int y, Size view) {
    final sx = size.width / view.width;
    final sy = size.height / view.height;
    // The pinned contour scales uniformly with the width of the layout.
    final area = mask.span(_floorPixel(y * sx), _ceilPixel((y + 1) * sx));
    // Check native sample centers that can receive this texel through the
    // linear filter, in addition to the projected standard-mask footprint.
    // The two axes can scale differently when the view is zoomed.
    final cy = (y + .5) * sy;
    final radiusY = math.max(1.0, sy);
    final samples = mask.span(
      math.max(0, _floorPixel(cy - .5 - radiusY) + 1),
      _ceilPixel(cy - .5 + radiusY),
    );
    if (area == null || samples == null) return null;
    final radiusX = math.max(1.0, sx);
    return (
      math.max(
        _ceilPixel((area.$1 + offsetX) / sx),
        _ceilPixel((samples.$1 + offsetX - .5 + radiusX) / sx - .5),
      ),
      math.min(
        _floorPixel((area.$2 + offsetX) / sx),
        _floorPixel((samples.$2 + offsetX + .5 - radiusX) / sx - .5) + 1,
      ),
    );
  }
}

class CutoutProfile {
  const CutoutProfile(
    this.referenceSize,
    this.referenceDpr,
    this.standardPixels,
    this.mask, [
    this.panel,
  ]);
  final Size referenceSize;
  final int referenceDpr;
  final Rect standardPixels;
  final PixelRows mask;
  final DisplayMask? panel;

  BoxConstraints get standardConstraints => BoxConstraints(
        maxWidth: standardPixels.width / referenceDpr,
        maxHeight: standardPixels.height / referenceDpr,
      );

  CutoutGeometry resolve(Size view, double dpr, Size standardSize) {
    if (view.isEmpty || !view.isFinite || !dpr.isFinite || dpr <= 0) {
      return CutoutGeometry(Rect.zero, Path());
    }
    // Project in physical pixels first. DPR only converts the finished
    // geometry to the logical coordinates used for layout and painting.
    final scale = view.width / standardSize.width;
    final panelOffset = (standardSize.width - referenceSize.width) / 2;
    final origin = panelOffset * scale;
    final display =
        panel ?? DisplayMask(standardSize, mask, offsetX: panelOffset);
    Rect? canvas;
    final leftLimit = origin + standardPixels.left * scale;
    final rightLimit = origin + standardPixels.right * scale;
    final leftSide = <Offset>[], rightSide = <Offset>[];
    final bottom = _floorPixel(mask.bottom * scale);
    for (var y = _ceilPixel(mask.top * scale); y < bottom; y++) {
      final (left, right) =
          mask.span(_floorPixel(y / scale), _ceilPixel((y + 1) / scale))!;
      final x1 =
          math.max(leftLimit, _ceilPixel(origin + left * scale).toDouble());
      final x2 =
          math.min(rightLimit, _floorPixel(origin + right * scale).toDouble());
      if (x2 <= x1) continue;

      final row = Rect.fromLTRB(x1, y.toDouble(), x2, y + 1.0);
      var paint = row;
      if (panel != null || view != display.size) {
        final safe = display.safeSpan(y, view);
        paint = safe == null
            ? Rect.zero
            : Rect.fromLTRB(
                math.max(x1, safe.$1.toDouble()),
                row.top,
                math.min(x2, safe.$2.toDouble()),
                row.bottom,
              );
      }
      // Preserve the established builder canvas, including mini's native
      // panel limits. Zoom filtering on other models affects only the paint.
      final layout = panel == null ? row : paint;
      if (!layout.isEmpty) canvas = canvas?.expandToInclude(layout) ?? layout;
      if (!paint.isEmpty) {
        _extendEdge(leftSide, paint.left / dpr, y, dpr);
        _extendEdge(rightSide, paint.right / dpr, y, dpr);
      }
    }
    if (canvas == null) return CutoutGeometry(Rect.zero, Path());
    final bounds = Rect.fromLTRB(
      canvas.left / dpr,
      canvas.top / dpr,
      canvas.right / dpr,
      canvas.bottom / dpr,
    );
    final path = Path();
    if (leftSide.isNotEmpty) {
      path.addPolygon([...leftSide, ...rightSide.reversed], true);
    }
    return CutoutGeometry(bounds, path.shift(-bounds.topLeft));
  }

  static void _extendEdge(List<Offset> edge, double x, int y, double dpr) {
    if (edge.isEmpty || edge.last.dx != x) {
      edge.add(Offset(x, y / dpr));
    } else {
      edge.removeLast();
    }
    edge.add(Offset(x, (y + 1) / dpr));
  }
}

class CutoutGeometry extends CustomClipper<Path> {
  const CutoutGeometry(this.bounds, this.path);

  final Rect bounds;
  final Path path;

  @override
  Path getClip(Size size) {
    if (size.width >= bounds.width - 1e-9 &&
        size.height >= bounds.height - 1e-9) {
      return path;
    }
    // Notch children can be smaller than the builder's bounds. Keep their
    // own overflow clipped and the hardware outline anchored at screen center.
    return Path.combine(
      PathOperation.intersect,
      path.shift(Offset((size.width - bounds.width) / 2, 0)),
      Path()..addRect(Offset.zero & size),
    );
  }

  @override
  bool shouldReclip(CutoutGeometry oldClipper) => oldClipper != this;
}
