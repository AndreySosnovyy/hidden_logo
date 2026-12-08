import 'dart:convert';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hidden_logo/src/parser.dart';

import '../utils.dart';

void main() {
  final fixtures =
      (jsonDecode(File('test/fixtures/cutout_layouts.json').readAsStringSync())
              as List)
          .cast<Map>();
  final expectedIds = {
    ...DeviceModel.values.map(TestUtils.getMachineIdentifier),
    'iPhone10,3',
    'iPhone11,6',
    'iPhone19,7',
  };
  for (final standard in [true, false]) {
    test(
        'measured profiles cover all supported identifiers (standard: $standard)',
        () {
      expect(
        fixtures
            .where((f) => (f['viewWidth'] == f['standardWidth']) == standard)
            .expand((f) => (f['identifiers'] as List).cast<String>()),
        unorderedEquals(expectedIds),
      );
    });
  }
  for (final f in fixtures.where((f) => f['viewWidth'] == f['standardWidth'])) {
    final b = (f['bounds'] as List).map((v) => (v as num).toDouble()).toList();
    for (final id in (f['identifiers'] as List).cast<String>()) {
      test('$id exposes its measured standard bounds and margin', () {
        final p = HiddenLogoParser(machineIdentifier: id);
        expect(p.logoConstraints.minWidth, 0);
        expect(p.logoConstraints.minHeight, 0);
        expect(p.logoConstraints.maxWidth, closeTo(b[2] - b[0], 1e-6));
        expect(p.logoConstraints.maxHeight, closeTo(b[3] - b[1], 1e-6));
        expect(p.dynamicIslandTopMargin, closeTo(b[1], 1e-6));
      });
    }
  }
  test('unknown devices have empty geometry', () {
    for (final id in [null, 'iPhone99,1']) {
      final parser = HiddenLogoParser(machineIdentifier: id);
      expect(
        parser.logoConstraints,
        const BoxConstraints(maxWidth: 0, maxHeight: 0),
      );
      expect(parser.dynamicIslandTopMargin, 0);
    }
  });
}
