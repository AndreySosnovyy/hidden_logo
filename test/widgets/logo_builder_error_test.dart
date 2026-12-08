import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hidden_logo/hidden_logo.dart';
import 'package:hidden_logo/src/device_info_service.dart';

import '../support/sdk_material.dart';

void main() {
  for (final (identifier, family) in [
    ('iPhone13,2', 'notch'),
    ('iPhone15,2', 'island'),
  ]) {
    testWidgets(
      'a throwing $family builder preserves the route, draft and focus',
      (tester) async {
        DeviceInfoService.setMockMachineIdentifier(identifier);
        addTearDown(DeviceInfoService.reset);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(400, 800);
        addTearDown(tester.view.reset);

        final error = StateError('$family logo failed');
        final appFocus = FocusNode();
        addTearDown(appFocus.dispose);
        FocusNode? builderFocus;
        Widget app({bool isVisible = true, bool throwOnBuild = false}) {
          Widget logo(BuildContext context, String kind) {
            builderFocus = Focus.maybeOf(context);
            if (throwOnBuild) throw error;
            return SizedBox.expand(key: ValueKey(kind));
          }

          return Focus(
            focusNode: appFocus,
            child: HiddenLogo(
              isVisible: isVisible,
              notchBuilder: (context, _) => logo(context, 'notch'),
              dynamicIslandBuilder: (context, _) => logo(context, 'island'),
              body: const MaterialApp(home: Scaffold(body: Text('Home'))),
            ),
          );
        }

        await tester.pumpWidget(app(isVisible: false));
        await tester.pumpAndSettle();
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        final route = MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: TextField()),
        );
        unawaited(navigator.push(route));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'unfinished draft');
        await tester.pump();
        final editor =
            tester.state<EditableTextState>(find.byType(EditableText));

        void expectDraftIntact() {
          expect(navigator.mounted, isTrue);
          expect(tester.state(find.byType(Navigator)), same(navigator));
          expect(route.isCurrent, isTrue);
          expect(tester.state(find.byType(EditableText)), same(editor));
          expect(editor.widget.controller.text, 'unfinished draft');
          expect(editor.widget.focusNode.hasPrimaryFocus, isTrue);
        }

        expectDraftIntact();
        await tester.pumpWidget(app(throwOnBuild: true));
        expect(tester.takeException(), same(error));
        expectDraftIntact();
        final fallback = find.byType(ErrorWidget);
        expect(
          tester.widget<ErrorWidget>(fallback).message,
          contains(error.message),
        );
        final fallbackRect = tester.getRect(fallback);
        expect(builderFocus, same(appFocus));

        await tester.pumpWidget(app());
        expect(tester.takeException(), isNull);
        expect(find.byType(ErrorWidget), findsNothing);
        expect(tester.getRect(find.byKey(ValueKey(family))), fallbackRect);
        expectDraftIntact();
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }
}
