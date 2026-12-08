import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hidden_logo/src/parser.dart';

import 'utils.dart';

List<String> cells(String line) => line
    .trim()
    .replaceAll(RegExp(r'^\||\|$'), '')
    .split('|')
    .map((cell) => cell.trim().toLowerCase())
    .toList();

String modelName(String cell) {
  final markup = RegExp(r'^(\*\*|__|\*|_|`)(.+)\1$').firstMatch(cell);
  return (markup?.group(2) ?? cell).replaceAll(RegExp(r'\s+'), '');
}

void main() {
  test('README lists each supported iPhone under its cutout type', () {
    final rows = File('README.md')
        .readAsLinesSync()
        .skipWhile((line) {
          final header = cells(line);
          return header.length != 2 ||
              !header.contains('notch') ||
              !header.contains('dynamic island');
        })
        .takeWhile((line) => line.trim().isNotEmpty && !line.startsWith('#'))
        .map(cells)
        .toList();
    expect(rows.length, greaterThan(1), reason: 'Missing README device table');
    final divider = matches(r'^:?-+:?$');
    expect(rows[1], [divider, divider]);

    for (final type in LogoType.values) {
      final column = rows.first.indexOf(
        type == LogoType.notch ? 'notch' : 'dynamic island',
      );
      final documented = [
        for (final row in rows.skip(2))
          if (column < row.length && row[column].isNotEmpty)
            modelName(row[column]),
      ];
      final supported = DeviceModel.values.where((model) {
        final id = TestUtils.getMachineIdentifier(model);
        return HiddenLogoParser(machineIdentifier: id).iPhonesLogoType == type;
      });
      final names = supported.map(
        (model) => model.name.substring('iPhone'.length).toLowerCase(),
      );
      expect(
        documented,
        unorderedEquals(names),
        reason: 'README devices for ${type.name}',
      );
    }
  });
}
