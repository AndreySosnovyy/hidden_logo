import 'package:flutter_test/flutter_test.dart';
import 'package:hidden_logo/hidden_logo.dart';
import 'package:hidden_logo/src/device_info_service.dart';

import '../support/sdk_material.dart';

Future<String?> _selectAll(WidgetTester tester, Widget child) async {
  String? selected;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SelectionArea(
          onSelectionChanged: (content) => selected = content?.plainText,
          child: child,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  Actions.invoke(
    tester.element(find.byWidget(child)),
    const SelectAllTextIntent(SelectionChangedCause.keyboard),
  );
  await tester.pump();
  return selected;
}

void main() {
  testWidgets('Select All includes ordinary brand text', (tester) async {
    expect(await _selectAll(tester, const Text('BRAND')), 'BRAND');
  });

  for (final identifier in ['iPhone13,2', 'iPhone15,2']) {
    testWidgets(
      'RichText using the $identifier logo builder context stays unselected',
      (tester) async {
        DeviceInfoService.setMockMachineIdentifier(identifier);
        addTearDown(DeviceInfoService.reset);
        await tester.binding.setSurfaceSize(const Size(393, 852));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        Widget logo(BuildContext context, BoxConstraints _) => RichText(
              text: const TextSpan(text: 'BRAND'),
              selectionRegistrar: SelectionContainer.maybeOf(context),
              selectionColor: const Color(0xff0000ff),
            );
        final selected = await _selectAll(
          tester,
          HiddenLogo(
            body: const Center(child: Text('DOCUMENT')),
            notchBuilder: logo,
            dynamicIslandBuilder: logo,
          ),
        );
        expect(find.text('BRAND', findRichText: true), findsOneWidget);
        expect(selected, 'DOCUMENT');
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    for (final visible in [true, false]) {
      testWidgets(
        'Select All selects only the body on $identifier (isVisible: $visible)',
        (tester) async {
          DeviceInfoService.setMockMachineIdentifier(identifier);
          addTearDown(DeviceInfoService.reset);
          await tester.binding.setSurfaceSize(const Size(393, 852));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final selected = await _selectAll(
            tester,
            HiddenLogo(
              isVisible: visible,
              body: const Center(child: Text('DOCUMENT')),
              notchBuilder: (_, __) => const Text('BRAND'),
              dynamicIslandBuilder: (_, __) => const Text('BRAND'),
            ),
          );
          expect(find.text('BRAND'), visible ? findsOneWidget : findsNothing);
          expect(selected, 'DOCUMENT');
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );
    }
  }
}
