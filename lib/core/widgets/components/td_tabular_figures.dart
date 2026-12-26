import 'dart:ui';

/// Digits of one width, for a number that changes in place: a live clock, a
/// BPM or the reading under a finger. Set it as a [TextStyle.fontFeatures] in
/// the sans font, which has the figures; the hand font has none.
const List<FontFeature> tdTabularFigures = [FontFeature.tabularFigures()];
