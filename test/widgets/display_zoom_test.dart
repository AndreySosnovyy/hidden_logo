import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hidden_logo/hidden_logo.dart';
import 'package:hidden_logo/src/device_info_service.dart';

import '../support/sdk_material.dart';

void main() {
  const logoKey = ValueKey('logo');

  Future<void> pumpLogo(WidgetTester tester, String identifier) async {
    DeviceInfoService.reset();
    DeviceInfoService.setMockMachineIdentifier(identifier);
    Widget logo(BuildContext context, BoxConstraints constraints) => SizedBox(
          key: logoKey,
          width: constraints.maxWidth,
          height: constraints.maxHeight,
        );
    await tester.pumpWidget(
      MaterialApp(
        home: const Scaffold(),
        builder: (context, child) => HiddenLogo(
          body: child!,
          notchBuilder: logo,
          dynamicIslandBuilder: logo,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    DeviceInfoService.reset();
  });

  testWidgets(
      'falls back to standard geometry when display metrics are missing',
      (tester) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.display.size = Size.zero;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.display.reset);
    await pumpLogo(tester, 'iPhone18,1');
    expect(tester.getSize(find.byKey(logoKey)).width, closeTo(376 / 3, 0.0001));
    expect(tester.getTopLeft(find.byKey(logoKey)).dy, 14);
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('changing DPR keeps the physical cutout fixed', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.display.size = tester.view.physicalSize;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.display.reset);
    await pumpLogo(tester, 'iPhone13,2');
    final original = tester.getRect(find.byKey(logoKey));
    for (final dpr in [2.0, 4.0]) {
      tester.view.devicePixelRatio = dpr;
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byKey(logoKey));
      expect(rect.left * dpr, closeTo(original.left * 3, 1e-6));
      expect(rect.width * dpr, closeTo(original.width * 3, 1e-6));
      expect(rect.height * dpr, closeTo(original.height * 3, 1e-6));
    }
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('does not mistake a MediaQuery override for Display Zoom',
      (tester) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.display.size = const Size(1206, 2622);
    addTearDown(tester.view.reset);
    addTearDown(tester.view.display.reset);
    DeviceInfoService.setMockMachineIdentifier('iPhone18,1');
    await tester.pumpWidget(
      MaterialApp(
        home: const Scaffold(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(size: const Size(200, 500)),
          child: HiddenLogo(
            body: child!,
            notchBuilder: (_, __) => const SizedBox.shrink(),
            dynamicIslandBuilder: (_, constraints) => SizedBox(
              key: logoKey,
              width: constraints.maxWidth,
              height: constraints.maxHeight,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(logoKey)).width, closeTo(376 / 3, 0.0001));
    expect(
      tester.getSize(find.byKey(logoKey)).height,
      closeTo(110 / 3, 0.0001),
    );
    expect(tester.getTopLeft(find.byKey(logoKey)).dy, 14);
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('repositions the logo when the view metrics change',
      (tester) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.display.size = const Size(1206, 2622);
    addTearDown(tester.view.reset);
    addTearDown(tester.view.display.reset);
    await pumpLogo(tester, 'iPhone18,1');
    expect(tester.getSize(find.byKey(logoKey)).width, closeTo(376 / 3, 0.0001));
    expect(
      tester.getSize(find.byKey(logoKey)).height,
      closeTo(110 / 3, 0.0001),
    );

    tester.view.physicalSize = const Size(1125, 2436);
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(logoKey)).width,
      closeTo(349 / 3, 0.0001),
    );
    expect(
      tester.getTopLeft(find.byKey(logoKey)).dy,
      closeTo(40 / 3, 0.0001),
    );

    tester.view.physicalSize = const Size(2436, 1125);
    await tester.pumpAndSettle();
    expect(find.byKey(logoKey), findsNothing);
    tester.view.physicalSize = const Size(1206, 2622);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(logoKey)).width, closeTo(376 / 3, 0.0001));
    expect(
      tester.getSize(find.byKey(logoKey)).height,
      closeTo(110 / 3, 0.0001),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });
}
