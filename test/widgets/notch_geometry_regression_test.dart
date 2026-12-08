import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hidden_logo/hidden_logo.dart';
import 'package:hidden_logo/src/device_info_service.dart';
import 'package:hidden_logo/src/parser.dart';

import '../utils.dart';

void main() {
  // Xcode 27A266a framebufferMask PDFs, identified by filename in the fixture.
  // Each entry in opaqueWidths is the narrowest fully hidden, centered span
  // (in standard render pixels) across all rows of one logical point. The
  // antialiased boundary is excluded. Widths decrease towards the bottom.
  final masks = (jsonDecode(
    File('test/fixtures/notch_masks.json').readAsStringSync(),
  ) as List)
      .cast<Map<String, dynamic>>();

  test('measured profiles cover all supported notch identifiers', () {
    final measured = masks.expand(
      (mask) => (mask['identifiers'] as List).cast<String>(),
    );
    expect(
      measured,
      unorderedEquals([
        ...TestUtils.iPhonesWithNotch.map(TestUtils.getMachineIdentifier),
        'iPhone10,3', // iPhone X alias
        'iPhone11,6', // iPhone XS Max alias
      ]),
    );
  });

  for (final mask in masks) {
    final dpr = mask['dpr'] as int;
    final standardWidth = mask['standardWidth'] as int;
    final displayWidth = mask['displayWidth'] as int;
    final opaqueWidths = (mask['opaqueWidths'] as List).cast<int>();
    for (final id in (mask['identifiers'] as List).cast<String>()) {
      for (final viewWidth in [standardWidth, mask['zoomWidth'] as int]) {
        final mode = viewWidth == standardWidth ? 'standard' : 'synthetic Zoom';
        testWidgets('$id contains a filled notch ($mode, width $viewWidth)',
            (tester) async {
          debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
          DeviceInfoService.setMockMachineIdentifier(id);
          tester.view.devicePixelRatio = dpr.toDouble();
          // Only the portrait width participates in Display Zoom scaling.
          Size portrait(int width) => Size(width.toDouble(), width * 2.0);
          tester.view.physicalSize = portrait(viewWidth);
          tester.view.display.size = portrait(displayWidth);
          final key = GlobalKey();
          try {
            await tester.pumpWidget(
              RepaintBoundary(
                key: key,
                child: HiddenLogo(
                  body: const ColoredBox(color: Color(0xffffffff)),
                  notchBuilder: (_, __) => const SizedBox.expand(
                    child: ColoredBox(color: Color(0xffff0000)),
                  ),
                  dynamicIslandBuilder: (_, __) => const SizedBox.shrink(),
                ),
              ),
            );
            await tester.pumpAndSettle();
            final boundary = tester.renderObject<RenderRepaintBoundary>(
              find.byKey(key),
            );
            await tester.runAsync(() async {
              final layer = boundary.debugLayer! as OffsetLayer;
              final image = await layer.toImage(
                Rect.fromLTWH(0, 0, viewWidth / dpr, 64),
                pixelRatio: dpr.toDouble(),
              );
              try {
                final pixels = (await image.toByteData(
                  format: ui.ImageByteFormat.rawRgba,
                ))!;
                var painted = 0;
                for (var y = 0; y < image.height; y++) {
                  // Map the whole rendered pixel to the standard mask. Taking
                  // the deepest band covers its full height in synthetic Zoom.
                  final band =
                      ((y + 1) * standardWidth - 1) ~/ (viewWidth * dpr);
                  final span =
                      band < opaqueWidths.length ? opaqueWidths[band] : 0;
                  final left =
                      (standardWidth - span) / 2 * viewWidth / standardWidth;
                  final right = viewWidth - left;
                  for (var x = 0; x < image.width; x++) {
                    final offset = (y * image.width + x) * 4;
                    if (pixels.getUint8(offset) <=
                        pixels.getUint8(offset + 1)) {
                      continue;
                    }
                    painted++;
                    if (x < left || x + 1 > right) {
                      fail('Logo escaped the opaque notch at ($x, $y)');
                    }
                  }
                }
                // The full rectangle must paint, at both render widths.
                // Exclude the fractional pixel at either end of each axis.
                final bounds =
                    HiddenLogoParser(machineIdentifier: id).logoConstraints;
                final scale = dpr * viewWidth / standardWidth;
                final width = (bounds.maxWidth * scale).floor() - 1;
                final height = (bounds.maxHeight * scale).floor() - 1;
                expect(painted, greaterThanOrEqualTo(width * height));
              } finally {
                image.dispose();
              }
            });
          } finally {
            await tester.pumpWidget(const SizedBox.shrink());
            debugDefaultTargetPlatformOverride = null;
            DeviceInfoService.reset();
            tester.view.reset();
            tester.view.display.reset();
          }
        });
      }
    }
  }
}
