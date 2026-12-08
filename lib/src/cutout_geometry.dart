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

/// Extra panel mask for mini models, whose display resamples the render grid.
class MiniDisplay {
  const MiniDisplay(this.width, this.height, this.mask);
  final int width;
  final int height;
  final PixelRows mask;

  (int, int)? safeSpan(int y, Size view) {
    final sx = width / view.width;
    final sy = height / view.height;
    // The pinned contour scales uniformly with the width of the layout.
    final area = mask.span(_floorPixel(y * sx), _ceilPixel((y + 1) * sx));
    // Check native sample centers that can receive this texel through the
    // linear filter, in addition to the projected standard-mask footprint.
    // The mini render and display grids have slightly different aspect ratios.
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
        _ceilPixel(area.$1 / sx),
        _ceilPixel((samples.$1 - .5 + radiusX) / sx - .5),
      ),
      math.min(
        _floorPixel(area.$2 / sx),
        _floorPixel((samples.$2 + .5 - radiusX) / sx - .5) + 1,
      ),
    );
  }
}

class CutoutProfile {
  const CutoutProfile(
    this.referenceWidth,
    this.referenceDpr,
    this.standardPixels,
    this.mask, [
    this.panel,
  ]);
  final int referenceWidth;
  final int referenceDpr;
  final Rect standardPixels;
  final PixelRows mask;
  final MiniDisplay? panel;

  BoxConstraints get standardConstraints => BoxConstraints(
        maxWidth: standardPixels.width / referenceDpr,
        maxHeight: standardPixels.height / referenceDpr,
      );

  CutoutGeometry resolve(Size view, double dpr, int standardWidth) {
    if (view.isEmpty || !view.isFinite || !dpr.isFinite || dpr <= 0) {
      return CutoutGeometry(Rect.zero, Path());
    }
    // Project in physical pixels first. DPR only converts the finished
    // geometry to the logical coordinates used for layout and painting.
    final scale = view.width / standardWidth;
    final origin = (view.width - referenceWidth * scale) / 2;
    final leftLimit = origin + standardPixels.left * scale;
    final rightLimit = origin + standardPixels.right * scale;
    final leftSide = <Offset>[], rightSide = <Offset>[];
    final bottom = _floorPixel(mask.bottom * scale);
    for (var y = _ceilPixel(mask.top * scale); y < bottom; y++) {
      final (left, right) =
          mask.span(_floorPixel(y / scale), _ceilPixel((y + 1) / scale))!;
      var x1 = _ceilPixel(origin + left * scale);
      var x2 = _floorPixel(origin + right * scale);
      if (panel != null) {
        final safe = panel!.safeSpan(y, view);
        if (safe == null) continue;
        x1 = math.max(x1, safe.$1);
        x2 = math.min(x2, safe.$2);
      }
      // The notch shoulders can cut through otherwise fully hidden pixels.
      final clippedLeft = math.max(leftLimit, x1.toDouble());
      final clippedRight = math.min(rightLimit, x2.toDouble());
      if (clippedRight <= clippedLeft) continue;
      _extendEdge(leftSide, clippedLeft / dpr, y, dpr);
      _extendEdge(rightSide, clippedRight / dpr, y, dpr);
    }
    if (leftSide.isEmpty) return CutoutGeometry(Rect.zero, Path());
    final path = Path()..addPolygon([...leftSide, ...rightSide.reversed], true);
    // Path stores 32-bit coordinates. Keep the builder dimensions in double
    // precision, including the fractional position of both notch shoulders.
    final bounds = Rect.fromLTRB(
      leftSide.map((p) => p.dx).reduce(math.min),
      leftSide.first.dy,
      rightSide.map((p) => p.dx).reduce(math.max),
      leftSide.last.dy,
    );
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
