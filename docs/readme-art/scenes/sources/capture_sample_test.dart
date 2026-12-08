import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hidden_logo/hidden_logo.dart';
import 'package:hidden_logo/src/device_info_service.dart';

const ink = Color(0xff17191b);

class RecorderMark extends CustomPainter {
  const RecorderMark(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = ink;
    final corners = Path()
      ..moveTo(0, 0)
      ..lineTo(14, 0)
      ..lineTo(14, 3.8)
      ..lineTo(3.8, 3.8)
      ..lineTo(3.8, 13)
      ..lineTo(0, 13)
      ..close()
      ..moveTo(49, 22)
      ..lineTo(35, 22)
      ..lineTo(35, 18.2)
      ..lineTo(45.2, 18.2)
      ..lineTo(45.2, 9)
      ..lineTo(49, 9)
      ..close();
    canvas.drawPath(corners, p);
    for (int i = 0; i < 5; i++) {
      final wave = (1 + math.sin(2 * math.pi * t + i * 1.35)) / 2;
      final height = 4 + wave * (i == 0 || i == 4 ? 6 : 13);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(13.5 + i * 4.8, 11 - height / 2, 2.7, height),
          const Radius.circular(1.35),
        ),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(RecorderMark old) => old.t != t;
}

class Play extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    c.drawCircle(
      const Offset(15, 15),
      14.3,
      Paint()..color = const Color(0xff292b2d),
    );
    c.drawPath(
      Path()
        ..moveTo(12, 9)
        ..lineTo(22, 15)
        ..lineTo(12, 21)
        ..close(),
      Paint()..color = const Color(0xffffffff),
    );
  }

  @override
  bool shouldRepaint(Play old) => false;
}

class Recordings extends StatelessWidget {
  const Recordings({required this.safeTop, super.key});
  final double safeTop;
  @override
  Widget build(BuildContext context) {
    Text text(
      String value,
      double size, {
      bool bold = false,
      Color color = ink,
    }) =>
        Text(
          value,
          style: TextStyle(
            fontFamily: bold ? 'SceneBold' : 'SceneRegular',
            color: color,
            fontSize: size,
            height: 1.05,
          ),
        );
    return ColoredBox(
      color: const Color(0xffffffff),
      child: Padding(
        padding: EdgeInsets.fromLTRB(19, safeTop, 19, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            text('Recordings', 28, bold: true),
            const SizedBox(height: 8),
            const SizedBox(
              height: 0.6,
              width: double.infinity,
              child: ColoredBox(color: Color(0xffc7c9cb)),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                CustomPaint(size: const Size(30, 30), painter: Play()),
                const SizedBox(width: 11),
                text('Field notes', 16, bold: true),
                const Spacer(),
                text('02:18', 14, color: const Color(0xff50555a)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// From the repository root on macOS, set SCENE_OUTPUT to a temporary directory
// and run flutter test docs/readme-art/scenes/sources/capture_sample_test.dart.
void main() {
  final location = Platform.environment['SCENE_OUTPUT'];
  if (location == null || location.isEmpty) {
    throw StateError('Set SCENE_OUTPUT to a temporary directory.');
  }
  final output = Directory(location)..createSync(recursive: true);
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final entry in {
      'SceneRegular': 'Arial.ttf',
      'SceneBold': 'Arial Bold.ttf',
    }.entries) {
      final file = File('/System/Library/Fonts/Supplemental/${entry.value}');
      final bytes = await file.readAsBytes();
      await (FontLoader(entry.key)
            ..addFont(Future.value(ByteData.sublistView(bytes))))
          .load();
    }
  });
  for (final entry in {
    '12': (390.0, 844.0, 'iPhone13,2', 43.0),
    '15': (393.0, 852.0, 'iPhone16,1', 58.0),
  }.entries) {
    testWidgets('render model ${entry.key}', (tester) async {
      final (width, height, id, safeTop) = entry.value;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      tester.view.devicePixelRatio = 3;
      tester.view.physicalSize = Size(width * 3, height * 3);
      tester.view.display.size = tester.view.physicalSize;
      // This widget test lives with the artwork, outside the package test directory.
      // ignore: invalid_use_of_visible_for_testing_member
      DeviceInfoService.setMockMachineIdentifier(id);
      final ctrl = AnimationController(
        vsync: tester,
        duration: const Duration(seconds: 1),
      );
      const key = ValueKey('scene');
      Widget mark(BuildContext context, BoxConstraints _) => SizedBox(
            width: 49,
            height: 30,
            child: Center(
              child: AnimatedBuilder(
                animation: ctrl,
                builder: (c, w) => CustomPaint(
                  size: const Size(49, 22),
                  painter: RecorderMark(ctrl.value),
                ),
              ),
            ),
          );
      try {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: RepaintBoundary(
              key: key,
              child: HiddenLogo(
                body: SizedBox.expand(child: Recordings(safeTop: safeTop)),
                notchBuilder: mark,
                dynamicIslandBuilder: mark,
              ),
            ),
          ),
        );
        await tester.pump();
        final layer = tester
            .renderObject<RenderRepaintBoundary>(find.byKey(key))
            .debugLayer! as OffsetLayer;
        final count = entry.key == '15' ? 32 : 1;
        for (int i = 0; i < count; i++) {
          ctrl.value = i / 32;
          await tester.pump();
          await tester.runAsync(() async {
            final image = await layer.toImage(
              Rect.fromLTWH(0, 0, width, 150),
              pixelRatio: 3,
            );
            final bytes =
                (await image.toByteData(format: ui.ImageByteFormat.png))!;
            File('${output.path}/${entry.key}-$i.png')
                .writeAsBytesSync(bytes.buffer.asUint8List());
            image.dispose();
          });
        }
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        ctrl.dispose();
        // ignore: invalid_use_of_visible_for_testing_member
        DeviceInfoService.reset();
        debugDefaultTargetPlatformOverride = null;
        tester.view.reset();
        tester.view.display.reset();
      }
    });
  }
}
