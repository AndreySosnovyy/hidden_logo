// ignore_for_file: public_member_api_docs

import 'dart:async';

// Keep the SDK Material for Ink on Flutter 3.24 and later.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:flutter/widgets.dart';
import 'package:hidden_logo/src/cutout_geometry.dart';
import 'package:hidden_logo/src/device_info_service.dart';
import 'package:hidden_logo/src/parser.dart';
import 'package:hidden_logo/src/wrapper.dart';

class HiddenLogoBase extends StatefulWidget {
  const HiddenLogoBase({
    required this.body,
    required this.notchBuilder,
    required this.dynamicIslandBuilder,
    this.visibilityMode = LogoVisibilityMode.always,
    this.isVisible = true,
    super.key,
  });

  final Widget body;
  final LogoBuilder notchBuilder;
  final LogoBuilder dynamicIslandBuilder;
  final LogoVisibilityMode visibilityMode;
  final bool isVisible;

  @override
  State<HiddenLogoBase> createState() => _HiddenLogoBaseState();
}

class _HiddenLogoBaseState extends State<HiddenLogoBase>
    with WidgetsBindingObserver {
  late bool _isForeground;
  Timer? _retryTimer;
  bool _lookupInFlight = false;
  bool _needsRetry = false;
  int _lookupAttempts = 0;
  HiddenLogoParser? _parser;
  (CutoutProfile, Size, double, Size)? _metrics;
  CutoutGeometry? _geometry;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    _isForeground =
        lifecycleState == null || lifecycleState == AppLifecycleState.resumed;
    _lookupMachineIdentifier();
  }

  Future<void> _lookupMachineIdentifier() async {
    if (_lookupInFlight) return;
    _lookupInFlight = true;
    _lookupAttempts++;
    final result = await DeviceInfoService.getMachineIdentifierResult();
    if (!mounted) return;
    _lookupInFlight = false;
    _needsRetry = result.isTransientFailure;
    if (_needsRetry) {
      // Retry early registration failures twice, then wait for a resume event.
      // Unsupported platforms and successful null results never start a timer.
      if (_lookupAttempts < 3) {
        _retryTimer = Timer(
          Duration(milliseconds: 200 * _lookupAttempts),
          _lookupMachineIdentifier,
        );
      }
      return;
    }
    setState(() {
      _parser = HiddenLogoParser(machineIdentifier: result.identifier);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final wasForeground = _isForeground;
    switch (state) {
      case AppLifecycleState.resumed:
        _isForeground = true;
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _isForeground = false;
    }
    super.didChangeAppLifecycleState(state);
    if (_isForeground && !wasForeground && _needsRetry) {
      _retryTimer?.cancel();
      _lookupAttempts = 0;
      _lookupMachineIdentifier();
    }
    // The logo's visibility depends on foreground state only in
    // onlyInBackground mode. Avoid rebuilding the whole subtree otherwise.
    if (_isForeground != wasForeground &&
        widget.visibilityMode == LogoVisibilityMode.onlyInBackground) {
      setState(() {});
    }
  }

  @override
  void didChangeMetrics() {
    // Display Zoom changes the view's rendering size while the display keeps
    // its native pixel dimensions. Recompute both the logo size and its offset.
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return OrientationBuilder(
      builder: (context, orientation) {
        final parser = _parser;
        final showLogo = orientation == Orientation.portrait &&
            parser != null &&
            parser.isTargetDevice &&
            widget.isVisible &&
            (widget.visibilityMode == LogoVisibilityMode.always ||
                !_isForeground);
        Widget? overlay;
        if (showLogo) {
          final view = View.of(context);
          final profile = parser.cutoutProfile!;
          final dpr = view.devicePixelRatio;
          final width = view.physicalSize.width;
          final standardSize = parser.standardRenderSize;
          final metrics = (profile, view.physicalSize, dpr, standardSize);
          if (_metrics != metrics) {
            _geometry = profile.resolve(view.physicalSize, dpr, standardSize);
            _metrics = metrics;
          }
          final geometry = _geometry!;
          final bounds = geometry.bounds;
          if (!bounds.isEmpty) {
            final isNotch = parser.iPhonesLogoType == LogoType.notch;
            final centerOffset = bounds.center.dx - width / (2 * dpr);
            // Measure from the top of this Stack. A SafeArea in the body leaves
            // the logo in place. Top padding around HiddenLogo moves it down.
            // In add-to-app, a FlutterViewController below a native bar cannot
            // paint the logo above its view.
            overlay = Positioned(
              top: bounds.top,
              left: centerOffset,
              right: -centerOffset,
              child: Align(
                alignment: Alignment.topCenter,
                child: SelectionContainer.disabled(
                  child: Builder(
                    builder: (context) =>
                        _buildLogo(context, geometry, isNotch),
                  ),
                ),
              ),
            );
          }
        }
        // Keep the body in the same element slot while lookup, orientation,
        // and visibility change. A positioned overlay cannot size the body.
        return Stack(
          alignment: Alignment.topLeft,
          fit: StackFit.passthrough,
          children: [widget.body, if (overlay != null) overlay],
        );
      },
    );
  }

  Widget _buildLogo(
    BuildContext context,
    CutoutGeometry geometry,
    bool isNotch,
  ) {
    final bounds = geometry.bounds;
    final constraints = BoxConstraints(
      maxWidth: bounds.width,
      maxHeight: bounds.height,
    );
    final logoBuilder =
        isNotch ? widget.notchBuilder : widget.dynamicIslandBuilder;
    // The callback sees the application's focus and Material, with selection
    // disabled. Invoke it below the clip so Flutter confines build errors too.
    final logo = Builder(builder: (_) => logoBuilder(context, constraints));
    final inkSurface = Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle.of(context).wrap(context, logo),
    );
    return ExcludeFocus(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: SizedBox(
            width: bounds.width,
            height: bounds.height,
            child: isNotch
                ? Align(
                    alignment: Alignment.topCenter,
                    child: ClipPath(clipper: geometry, child: inkSurface),
                  )
                : ClipPath(clipper: geometry, child: Center(child: inkSurface)),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
