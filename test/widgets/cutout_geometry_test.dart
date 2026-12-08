import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hidden_logo/hidden_logo.dart';
import 'package:hidden_logo/src/device_info_service.dart';

List<dynamic> _fixtures(String name) =>
    jsonDecode(File('test/fixtures/$name.json').readAsStringSync()) as List;

// For each source mask, project the entire render pixel onto its native grid.
// Only source pixels wholly hidden by every relevant reference may be painted.
typedef _Row = (int, int);

List<_Row?> _notchRows(List<dynamic> bands) {
  final rows = <_Row?>[];
  for (final band in bands.cast<List<dynamic>>()) {
    while (rows.length < (band[0] as int)) {
      rows.add((band[1] as int, band[2] as int));
    }
  }
  return rows;
}

// Work backwards from the first exposed native sample at either edge.
// A texel is safe only if all samples reached by its filter are in the mask.
List<_Row?> _filterReference(
  List<_Row?> panel,
  int vw,
  int vh,
  int dw,
  int dh,
) {
  final sx = vw / dw, sy = vh / dh;
  final rows = <_Row?>[];
  for (var y = 0; y < 200; y++) {
    var left = 0, right = vw;
    for (var j = 0; j <= panel.length; j++) {
      if (((j + .5) * sy - (y + .5)).abs() >= math.max(1.0, sy) - 1e-8) {
        continue;
      }
      if (j == panel.length || panel[j] == null) {
        right = 0;
        break;
      }
      final (l, r) = panel[j]!;
      while (left < right &&
          left + .5 - (l - .5) * sx < math.max(1.0, sx) - 1e-8) {
        left++;
      }
      while (left < right &&
          (r + .5) * sx - (right - .5) < math.max(1.0, sx) - 1e-8) {
        right--;
      }
    }
    rows.add(left < right ? (left, right) : null);
  }
  return rows;
}

// Sample the rendered frame onto the native panel, independently of the
// inverse-footprint test above. A nonzero red contribution on an exposed
// sample reproduces the fringe observed with a magnified Core Animation layer.
void _checkPanelSamples(
  ByteData bytes,
  int renderWidth,
  int renderHeight,
  int panelWidth,
  int panelHeight,
  List<_Row?> mask,
) {
  final sx = renderWidth / panelWidth, sy = renderHeight / panelHeight;
  int red(int x, int y) => 255 - bytes.getUint8(4 * (y * renderWidth + x) + 1);
  for (var y = 0; y < mask.length + 1; y++) {
    final fy = math.max(0.0, (y + .5) * sy - .5);
    final y0 = fy.floor(), wy = fy - y0;
    if ((y0 + 1) * renderWidth * 4 >= bytes.lengthInBytes) break;
    final span = y < mask.length ? mask[y] : null;
    for (var x = 0; x < panelWidth; x++) {
      if (span != null && x >= span.$1 && x < span.$2) continue;
      final fx = ((x + .5) * sx - .5).clamp(0.0, renderWidth - 1.0);
      final x0 = fx.floor(), x1 = math.min(x0 + 1, renderWidth - 1);
      final wx = fx - x0;
      final top = (1 - wx) * red(x0, y0) + wx * red(x1, y0);
      final bottom = (1 - wx) * red(x0, y0 + 1) + wx * red(x1, y0 + 1);
      if ((1 - wy) * top + wy * bottom > 1e-6) {
        fail('Magnification exposed paint at panel pixel ($x,$y)');
      }
    }
  }
}

void main() {
  final notches = {for (final m in _fixtures('notch_masks')) m['profile']: m};
  final islands = jsonDecode(
    File('test/fixtures/dynamic_island_masks.json').readAsStringSync(),
  )['maskShapes'] as Map;
  final cases = _fixtures('cutout_layouts');
  final mini =
      cases.firstWhere((f) => f['identifiers'].contains('iPhone13,1')) as Map;
  final expected = (mini['bounds'] as List).cast<num>();
  // Additional viewport, including the 750 x 1624 resampling counterexample.
  cases.add({
    ...mini,
    'viewWidth': 750,
    'viewHeight': 1624,
    'bounds': [expected[0] * 2 / 3, 0, expected[2] * 2 / 3, 67 / 3],
  });
  cases.add({
    ...mini,
    'viewWidth': 1080,
    'viewHeight': 2340,
    'bounds': [expected[0] * 1080 / 1125, 0, expected[2] * 1080 / 1125, 98 / 3],
  });
  for (final f in cases) {
    final sw = f['standardWidth'] as int;
    final vw = f['viewWidth'] as int;
    final dw = f['displayWidth'] as int;
    final dpr = (f['dpr'] as int).toDouble();
    final b = (f['bounds'] as List).map((v) => (v as num).toDouble()).toList();
    final notch = notches[f['profile']];
    final references = <(int, List<_Row?>)>[];
    if (notch != null) {
      references.add((sw, _notchRows(notch['pdfBands'] as List)));
      references.add((dw, _notchRows(notch['simulatorBands'] as List)));
    } else {
      final rows = List<_Row?>.filled(200, null);
      for (final r in islands[f['profile']]['rows'] as List) {
        rows[r[0] as int] = (sw ~/ 2 + (r[1] as int), sw ~/ 2 + (r[2] as int));
      }
      references.add((sw, rows));
    }

    final nativeRows = references.last.$2;
    // At 1:1 all native samples coincide with render pixels. At other
    // sizes require containment after the panel samples the Flutter raster.
    if (vw != dw || f['viewHeight'] != f['displayHeight']) {
      final panels = references.where((ref) => ref.$1 == dw).toList();
      for (final (_, panel) in panels) {
        references.add(
          (
            vw,
            _filterReference(
              panel,
              vw,
              f['viewHeight'] as int,
              dw,
              f['displayHeight'] as int,
            ),
          ),
        );
      }
    }

    for (final id in (f['identifiers'] as List).cast<String>()) {
      testWidgets('$id occupies its measured contour at $vw px', (t) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        DeviceInfoService.setMockMachineIdentifier(id);
        t.view.devicePixelRatio = dpr;
        t.view.physicalSize =
            Size(vw.toDouble(), (f['viewHeight'] as num).toDouble());
        t.view.display.size =
            Size(dw.toDouble(), (f['displayHeight'] as num).toDouble());
        final key = GlobalKey(), child = GlobalKey();
        Widget fill(BoxConstraints c) {
          expect(c.minWidth, 0);
          expect(c.minHeight, 0);
          expect(c.maxWidth, closeTo(b[2] - b[0], 1e-6));
          expect(c.maxHeight, closeTo(b[3] - b[1], 1e-6));
          return SizedBox.expand(
            key: child,
            child: const ColoredBox(color: Color(0xffff0000)),
          );
        }

        try {
          await t.pumpWidget(
            RepaintBoundary(
              key: key,
              child: HiddenLogo(
                body: const SizedBox.expand(
                  child: ColoredBox(color: Color(0xffffffff)),
                ),
                notchBuilder: (_, c) {
                  expect(notch, isNotNull);
                  return fill(c);
                },
                dynamicIslandBuilder: (_, c) {
                  expect(notch, isNull);
                  return fill(c);
                },
              ),
            ),
          );
          await t.pumpAndSettle();
          final origin = t.getTopLeft(find.byKey(child));
          expect(origin.dx, closeTo(b[0], 1e-6));
          expect(origin.dy, closeTo(b[1], 1e-6));
          final layer = (t
              .renderObject<RenderRepaintBoundary>(find.byKey(key))
              .debugLayer!) as OffsetLayer;
          await t.runAsync(() async {
            final image = await layer.toImage(
              Rect.fromLTWH(0, 0, vw / dpr, 200 / dpr),
              pixelRatio: dpr,
            );
            try {
              final bytes =
                  (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
              if (vw != dw || f['viewHeight'] != f['displayHeight']) {
                _checkPanelSamples(
                  bytes,
                  vw,
                  f['viewHeight'] as int,
                  dw,
                  f['displayHeight'] as int,
                  nativeRows,
                );
              }
              var colored = 0;
              var shoulderSignal = 0;
              for (var y = 0; y < image.height; y++) {
                var l = 0, r = vw;
                for (final (width, rows) in references) {
                  for (var j = y * width ~/ vw;
                      j < ((y + 1) * width + vw - 1) ~/ vw;
                      j++) {
                    final span = j < rows.length ? rows[j] : null;
                    if (span == null) {
                      r = 0;
                      break;
                    }
                    l = math.max(l, (span.$1 * vw + width - 1) ~/ width);
                    r = math.min(r, span.$2 * vw ~/ width);
                  }
                }
                for (var x = 0; x < image.width; x++) {
                  final paint =
                      255 - bytes.getUint8(4 * (image.width * y + x) + 1);
                  if (paint > 0) colored++;
                  if ((x < b[0] * dpr || x + 1 > b[2] * dpr) && paint < 255) {
                    shoulderSignal += paint;
                  }
                  if (x < l ||
                      x >= r ||
                      x + 1 <= b[0] * dpr - 1e-6 ||
                      x >= b[2] * dpr + 1e-6) {
                    if (paint != 0) {
                      fail('Paint escaped the measured cutout at ($x,$y)');
                    }
                  } else if (x >= b[0] * dpr + 1e-6 &&
                      x + 1 <= b[2] * dpr - 1e-6 &&
                      paint != 255) {
                    fail('Unfilled interior pixel ($x,$y)');
                  }
                }
              }
              expect(colored, greaterThan(10000));
              if (id == 'iPhone13,2' && vw == sw) {
                expect(
                  shoulderSignal,
                  greaterThan(0),
                  reason: 'Fractional shoulders must contribute to the paint.',
                );
              }
            } finally {
              image.dispose();
            }
          });
        } finally {
          await t.pumpWidget(const SizedBox.shrink());
          debugDefaultTargetPlatformOverride = null;
          DeviceInfoService.reset();
          t.view.reset();
          t.view.display.reset();
        }
      });
    }
  }
}
