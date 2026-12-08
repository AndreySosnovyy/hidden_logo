import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'cutout_geometry.dart';

/// {@template hidden_logo.LogoType}
/// Defines the type of hardware barrier where the logo can be positioned
/// on supported iPhone devices.
///
/// Different iPhone models have different hardware barriers at the top
/// of the screen that can hide logos during certain scenarios like
/// screenshots or app-switcher previews, depending on capture timing.
/// {@endtemplate}
enum LogoType {
  /// Hardware barrier found on the supported notch models, starting with iPhone X.
  /// The iPhone 16e and 17e use a notch
  /// despite being newer than the first Dynamic Island devices.
  ///
  /// The notch is a black cutout at the top center of the screen that
  /// houses the front camera and sensors. Logos placed behind the notch
  /// area are hidden from normal view and can appear in screenshots or
  /// app-switcher previews, depending on capture timing.
  notch,

  /// Hardware barrier found on the supported Dynamic Island models, starting
  /// with iPhone 14 Pro/Pro Max. See [DeviceModel] for the supported devices.
  ///
  /// The Dynamic Island is a pill-shaped interactive area at the top
  /// center of the screen. It's smaller than the notch and has rounded
  /// corners. Logos placed behind this area follow the same visibility
  /// rules as notch logos but are automatically clipped to rounded corners.
  dynamicIsland,
}

/// {@template hidden_logo.DeviceModel}
/// Enumeration of all iPhone models supported by the hidden_logo package.
///
/// This enum lists the explicitly supported iPhone models with a notch or
/// Dynamic Island hardware barrier where logos can be positioned. Unsupported
/// models, including iPhone Duo, are not enabled automatically. Each model has
/// specific size constraints and positioning
/// requirements for optimal logo placement.
///
/// The supported models are categorized into two groups:
/// - **Dynamic Island devices**: the supported models starting with iPhone
///   14 Pro/Pro Max, excluding the notch models iPhone 16e and 17e
/// - **Notch devices**: all other supported models
///
/// See [LogoType] for the hardware barrier types.
/// {@endtemplate}
enum DeviceModel {
  /// iPhone X
  iPhoneX,

  /// iPhone XR
  iPhoneXr,

  /// iPhone XS
  iPhoneXs,

  /// iPhone XS Max
  iPhoneXsMax,

  /// iPhone 11
  iPhone11,

  /// iPhone 11 Pro
  iPhone11Pro,

  /// iPhone 11 Pro Max
  iPhone11ProMax,

  /// iPhone 12
  iPhone12,

  /// iPhone 12 Mini
  iPhone12Mini,

  /// iPhone 12 Pro
  iPhone12Pro,

  /// iPhone 12 Pro Max
  iPhone12ProMax,

  /// iPhone 13
  iPhone13,

  /// iPhone 13 Mini
  iPhone13Mini,

  /// iPhone 13 Pro
  iPhone13Pro,

  /// iPhone 13 Pro Max
  iPhone13ProMax,

  /// iPhone 14
  iPhone14,

  /// iPhone 14 Plus
  iPhone14Plus,

  /// iPhone 14 Pro
  iPhone14Pro,

  /// iPhone 14 Pro Max
  iPhone14ProMax,

  /// iPhone 15
  iPhone15,

  /// iPhone 15 Plus
  iPhone15Plus,

  /// iPhone 15 Pro
  iPhone15Pro,

  /// iPhone 15 Pro Max
  iPhone15ProMax,

  /// iPhone 16
  iPhone16,

  /// iPhone 16 Plus
  iPhone16Plus,

  /// iPhone 16 Pro
  iPhone16Pro,

  /// iPhone 16 Pro Max
  iPhone16ProMax,

  /// iPhone 16e
  iPhone16e,

  /// iPhone 17
  iPhone17,

  /// iPhone Air
  iPhoneAir,

  /// iPhone 17 Pro
  iPhone17Pro,

  /// iPhone 17 Pro Max
  iPhone17ProMax,

  /// iPhone 17e
  iPhone17e,

  /// iPhone 18 Pro
  iPhone18Pro,

  /// iPhone 18 Pro Max
  iPhone18ProMax,
}

/// {@template hidden_logo.HiddenLogoParser}
/// Class that parses device information and provides information on how to
/// display child widget for HiddenLogo for current device.
/// {@endtemplate}
class HiddenLogoParser {
  /// Mapping of iPhone machine identifier suffixes to device models.
  /// Keys are the numeric part after "iPhone" prefix (e.g., "15,2" for iPhone 14 Pro).
  static const Map<String, DeviceModel> _iPhoneMachineIdentifiersMap = {
    '10,6': DeviceModel.iPhoneX,
    '10,3': DeviceModel.iPhoneX,
    '11,2': DeviceModel.iPhoneXs,
    '11,4': DeviceModel.iPhoneXsMax,
    '11,6': DeviceModel.iPhoneXsMax,
    '11,8': DeviceModel.iPhoneXr,
    '12,1': DeviceModel.iPhone11,
    '12,3': DeviceModel.iPhone11Pro,
    '12,5': DeviceModel.iPhone11ProMax,
    '13,1': DeviceModel.iPhone12Mini,
    '13,2': DeviceModel.iPhone12,
    '13,3': DeviceModel.iPhone12Pro,
    '13,4': DeviceModel.iPhone12ProMax,
    '14,2': DeviceModel.iPhone13Pro,
    '14,3': DeviceModel.iPhone13ProMax,
    '14,4': DeviceModel.iPhone13Mini,
    '14,5': DeviceModel.iPhone13,
    '14,7': DeviceModel.iPhone14,
    '14,8': DeviceModel.iPhone14Plus,
    '15,2': DeviceModel.iPhone14Pro,
    '15,3': DeviceModel.iPhone14ProMax,
    '15,4': DeviceModel.iPhone15,
    '15,5': DeviceModel.iPhone15Plus,
    '16,1': DeviceModel.iPhone15Pro,
    '16,2': DeviceModel.iPhone15ProMax,
    '17,3': DeviceModel.iPhone16,
    '17,4': DeviceModel.iPhone16Plus,
    '17,1': DeviceModel.iPhone16Pro,
    '17,2': DeviceModel.iPhone16ProMax,
    '17,5': DeviceModel.iPhone16e,
    '18,1': DeviceModel.iPhone17Pro,
    '18,2': DeviceModel.iPhone17ProMax,
    '18,3': DeviceModel.iPhone17,
    '18,4': DeviceModel.iPhoneAir,
    '18,5': DeviceModel.iPhone17e,
    '19,2': DeviceModel.iPhone18Pro,
    '19,3': DeviceModel.iPhone18ProMax,
    '19,7': DeviceModel.iPhone18ProMax,
  };

  /// Returns the machine identifier suffix for a given iPhone model.
  ///
  /// This method is primarily used for testing purposes to convert from
  /// a [DeviceModel] enum value back to its corresponding identifier suffix.
  ///
  /// For example:
  /// ```dart
  /// final id = HiddenLogoParser.getIPhoneMachineIdentifier(DeviceModel.iPhoneX);
  /// print(id); // "10,6"
  /// ```
  ///
  /// Returns `null` if the iPhone model is not found in the mapping.
  ///
  /// See also:
  /// * [currentIPhone] for the reverse operation (identifier to model)
  static String? getIPhoneMachineIdentifier(DeviceModel iPhone) {
    try {
      return _iPhoneMachineIdentifiersMap.entries
          .firstWhere((entry) => entry.value == iPhone)
          .key;
    } catch (_) {
      return null;
    }
  }

  /// {@macro hidden_logo.HiddenLogoParser}
  ///
  /// The [machineIdentifier] should be either:
  /// - `null` for non-iOS platforms or when device info is unavailable
  /// - A valid iOS machine identifier string (e.g., "iPhone15,2", "x86_64")
  ///
  /// Use `null` instead of empty string when no identifier is available.
  HiddenLogoParser({required this.machineIdentifier})
      : assert(
          machineIdentifier == null || machineIdentifier.isNotEmpty,
          'machineIdentifier must not be empty, use null instead',
        ),
        assert(
          machineIdentifier == null ||
              machineIdentifier.trim() == machineIdentifier,
          'machineIdentifier must not have leading or trailing whitespace',
        ),
        assert(
          machineIdentifier == null || !machineIdentifier.contains(' '),
          'machineIdentifier must not contain whitespace',
        );

  /// iOS machine identifier (e.g., "iPhone15,2")
  final String? machineIdentifier;

  /// Whether the current device is a supported iPhone model.
  ///
  /// Returns `true` if the current device is one of the supported iPhone models
  /// that have either a notch or Dynamic Island. Returns `false` for all other
  /// devices including iPads, non-Apple devices, or unsupported iPhone models.
  ///
  /// This is a convenience getter that checks if [currentIPhone] is not null.
  bool get isTargetIPhone => currentIPhone != null;

  /// The hardware barrier type for the current iPhone.
  ///
  /// Returns [LogoType.dynamicIsland] for the explicitly supported Dynamic Island
  /// models and [LogoType.notch] for the explicitly supported notch models.
  /// New or unknown iPhone identifiers are not inferred from their generation.
  ///
  /// **Important**: This getter assumes the device is a target iPhone. It will
  /// throw an assertion error if called on a non-target device. Always check
  /// [isTargetIPhone] first.
  ///
  /// Example:
  /// ```dart
  /// if (parser.isTargetIPhone) {
  ///   final logoType = parser.iPhonesLogoType;
  ///   if (logoType == LogoType.dynamicIsland) {
  ///     // Handle Dynamic Island
  ///   }
  /// }
  /// ```
  LogoType get iPhonesLogoType {
    assert(isTargetIPhone);
    switch (currentIPhone) {
      case DeviceModel.iPhone14Pro:
      case DeviceModel.iPhone14ProMax:
      case DeviceModel.iPhone15:
      case DeviceModel.iPhone15Plus:
      case DeviceModel.iPhone15Pro:
      case DeviceModel.iPhone15ProMax:
      case DeviceModel.iPhone16:
      case DeviceModel.iPhone16Plus:
      case DeviceModel.iPhone16Pro:
      case DeviceModel.iPhone16ProMax:
      case DeviceModel.iPhone17:
      case DeviceModel.iPhoneAir:
      case DeviceModel.iPhone17Pro:
      case DeviceModel.iPhone17ProMax:
      case DeviceModel.iPhone18Pro:
      case DeviceModel.iPhone18ProMax:
        return LogoType.dynamicIsland;
      case DeviceModel.iPhoneX:
      case DeviceModel.iPhoneXr:
      case DeviceModel.iPhoneXs:
      case DeviceModel.iPhoneXsMax:
      case DeviceModel.iPhone11:
      case DeviceModel.iPhone11Pro:
      case DeviceModel.iPhone11ProMax:
      case DeviceModel.iPhone12:
      case DeviceModel.iPhone12Mini:
      case DeviceModel.iPhone12Pro:
      case DeviceModel.iPhone12ProMax:
      case DeviceModel.iPhone13:
      case DeviceModel.iPhone13Mini:
      case DeviceModel.iPhone13Pro:
      case DeviceModel.iPhone13ProMax:
      case DeviceModel.iPhone14:
      case DeviceModel.iPhone14Plus:
      case DeviceModel.iPhone16e:
      case DeviceModel.iPhone17e:
        return LogoType.notch;
      case null:
        throw StateError('iPhonesLogoType called on non-target device');
    }
  }

  /// The specific iPhone model of the current device.
  ///
  /// Parses the machine identifier to determine which iPhone model is currently
  /// running the app. Returns `null` for non-iPhone devices or unsupported models.
  ///
  /// The detection is based on the device's machine identifier (e.g., "iPhone10,6"
  /// for iPhone X). This method safely handles edge cases like non-iPhone devices
  /// or corrupted device information.
  ///
  /// Example usage:
  /// ```dart
  /// final model = parser.currentIPhone;
  /// if (model == DeviceModel.iPhoneX) {
  ///   // Handle iPhone X specific logic
  /// }
  /// ```
  late final DeviceModel? currentIPhone = _resolveCurrentIPhone();

  DeviceModel? _resolveCurrentIPhone() {
    final machineId = machineIdentifier;
    if (machineId == null || machineId.isEmpty) return null;
    if (!machineId.startsWith('iPhone')) return null;

    final id = machineId.substring('iPhone'.length);
    if (id.isEmpty) return null;
    return _iPhoneMachineIdentifiersMap[id];
  }

  /// Whether the current device supports logo placement.
  ///
  /// Returns `true` only if the device meets all requirements for logo display:
  /// - Must be running on iOS platform
  /// - Must be a supported iPhone model with notch or Dynamic Island
  ///
  /// This combines platform detection with iPhone model validation to provide
  /// a single check for logo rendering eligibility.
  ///
  /// Example:
  /// ```dart
  /// if (parser.isTargetDevice) {
  ///   // Safe to display logo
  ///   final constraints = parser.logoConstraints;
  /// }
  /// ```
  bool get isTargetDevice {
    final isIOS = defaultTargetPlatform == TargetPlatform.iOS;
    if (isIOS && isTargetIPhone) return true;
    return false;
  }

  /// Measured cutout for the resolved model, shared by identifier aliases.
  CutoutProfile? get cutoutProfile => switch (currentIPhone) {
        DeviceModel.iPhoneX ||
        DeviceModel.iPhoneXs ||
        DeviceModel.iPhone11Pro =>
          notchX,
        DeviceModel.iPhoneXr || DeviceModel.iPhone11 => notchXR,
        DeviceModel.iPhoneXsMax || DeviceModel.iPhone11ProMax => notchXSMax,
        DeviceModel.iPhone12 || DeviceModel.iPhone12Pro => notch12,
        DeviceModel.iPhone12Mini => notch12Mini,
        DeviceModel.iPhone12ProMax => notch12ProMax,
        DeviceModel.iPhone13 ||
        DeviceModel.iPhone13Pro ||
        DeviceModel.iPhone14 ||
        DeviceModel.iPhone16e ||
        DeviceModel.iPhone17e =>
          notch13,
        DeviceModel.iPhone13Mini => notch13Mini,
        DeviceModel.iPhone13ProMax || DeviceModel.iPhone14Plus => notch13ProMax,
        DeviceModel.iPhone14Pro ||
        DeviceModel.iPhone15 ||
        DeviceModel.iPhone15Pro ||
        DeviceModel.iPhone16 =>
          island14Pro,
        DeviceModel.iPhone14ProMax ||
        DeviceModel.iPhone15Plus ||
        DeviceModel.iPhone15ProMax ||
        DeviceModel.iPhone16Plus =>
          island14ProMax,
        DeviceModel.iPhone16Pro ||
        DeviceModel.iPhone16ProMax ||
        DeviceModel.iPhone17 ||
        DeviceModel.iPhone17Pro ||
        DeviceModel.iPhone17ProMax =>
          island16Pro,
        DeviceModel.iPhoneAir => islandAir,
        DeviceModel.iPhone18Pro || DeviceModel.iPhone18ProMax => island18Pro,
        null => null,
      };

  /// The larger Pro Max displays share the shape measured on the Pro model.
  Size get standardRenderSize => switch (currentIPhone) {
        DeviceModel.iPhone16ProMax ||
        DeviceModel.iPhone17ProMax ||
        DeviceModel.iPhone18ProMax =>
          const Size(1320, 2868),
        _ => cutoutProfile?.referenceSize ?? Size.zero,
      };

  /// Maximum standard-layout width and height passed to the logo builder.
  /// The painted contour rounds the lower notch corners and both island ends.
  /// The widget resolves the bounds again on the current render pixel grid
  /// for Display Zoom. Unsupported models have zero maximum dimensions.
  BoxConstraints get logoConstraints =>
      cutoutProfile?.standardConstraints ??
      const BoxConstraints(maxWidth: 0, maxHeight: 0);

  /// Standard portrait offset from the screen top to the first opaque row.
  double get dynamicIslandTopMargin {
    final profile = cutoutProfile;
    return profile == null
        ? 0
        : profile.standardPixels.top / profile.referenceDpr;
  }
}
