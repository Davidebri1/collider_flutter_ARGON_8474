import 'package:flutter/material.dart';

/// The typefaces the app ships with.
///
/// Instrument Sans and Cormorant Garamond are bundled in the app rather than
/// pulled from a font CDN at runtime. A device with no network, or a blocked
/// font host, must still render the product in its own type - a silent
/// fallback to the system face is a different product.
class AppFonts {
  AppFonts._();

  /// The reading face: labels, body, titles.
  static const instrumentSans = 'Instrument Sans';

  /// The display face: cinematic headers.
  static const cormorantGaramond = 'Cormorant Garamond';

  /// Text in the reading face.
  static TextStyle sans({
    required double fontSize,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? height,
    double letterSpacing = 0,
    List<Shadow>? shadows,
    TextDecoration? decoration,
  }) =>
      TextStyle(
        fontFamily: instrumentSans,
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        shadows: shadows,
        decoration: decoration,
      );

  /// Text in the display face.
  static TextStyle display({
    required double fontSize,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double letterSpacing = 0.4,
  }) =>
      TextStyle(
        fontFamily: cormorantGaramond,
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: letterSpacing,
      );
}