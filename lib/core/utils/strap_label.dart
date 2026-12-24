/// Whether an advertised name is a strap's; other watches in the room are not.
bool isStrapName(String name) => name.toLowerCase().contains('helio');

/// The last four hex digits of a strap MAC, e.g. `A3F2`, or `''` without one.
String strapMacSuffix(String? mac) {
  final hex = (mac ?? '')
      .replaceAll(':', '')
      .replaceAll('-', '')
      .replaceAll(' ', '')
      .toUpperCase();
  return hex.length >= 4 ? hex.substring(hex.length - 4) : hex;
}

/// `HELIO ..A3F2` from the saved name and MAC, as the Strap page draws it.
String buildStrapLabel(String? name, String? mac) {
  final suffix = strapMacSuffix(mac);
  final shown = (name ?? '').trim();
  final base = shown.isEmpty
      ? (suffix.isEmpty ? '' : '..$suffix')
      : (suffix.isEmpty ? shown : '$shown ..$suffix');
  return base.isEmpty ? '' : base.toUpperCase();
}
