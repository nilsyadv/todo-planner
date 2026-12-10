import 'dart:io' show Platform;

import 'package:flutter/painting.dart';
import 'package:google_fonts/google_fonts.dart';

/// A handwritten look (Caveat) for notes. Fetched once by google_fonts, like
/// the theme fonts; tests and a failed download keep the plain style (tests
/// never select fonts: there is no network there).
TextStyle handwriting(TextStyle? base, {double? size, FontWeight? weight}) {
  final s = (base ?? const TextStyle()).copyWith(
    fontSize: size,
    fontWeight: weight,
  );
  if (Platform.environment.containsKey('FLUTTER_TEST')) return s;
  try {
    return GoogleFonts.getFont('Caveat', textStyle: s);
  } catch (_) {
    return s;
  }
}
