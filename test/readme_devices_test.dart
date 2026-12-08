import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hidden_logo/src/parser.dart';
import 'package:markdown/markdown.dart' as md;

import 'utils.dart';

List<List<String>> tableRows(md.Element table) {
  return [
    for (final section in table.children!.whereType<md.Element>())
      for (final row in section.children!.whereType<md.Element>())
        [
          for (final cell in row.children!)
            cell.textContent.toLowerCase().replaceAll(RegExp(r'\s+'), ''),
        ],
  ];
}

void main() {
  test('README lists each supported iPhone under its cutout type', () {
    final markdown = md.Document(extensionSet: md.ExtensionSet.gitHubFlavored);
    final blocks = markdown.parseLines(File('README.md').readAsLinesSync());
    final tables = blocks
        .whereType<md.Element>()
        .where((block) => block.tag == 'table')
        .map(tableRows);
    final devices = tables.where(
      (rows) =>
          rows.first.contains('notch') && rows.first.contains('dynamicisland'),
    );
    expect(devices, hasLength(1), reason: 'Expected one README device table');
    final rows = devices.single;

    for (final type in LogoType.values) {
      final column = rows.first.indexOf(type.name.toLowerCase());
      final documented = rows
          .skip(1)
          .map((row) => row[column])
          .where((cell) => cell.isNotEmpty);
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
