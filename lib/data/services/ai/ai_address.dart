import 'dart:io';

/// The address of an AI service as typed, and what it says about where the
/// data goes.
class AiAddress {
  const AiAddress._(this.host, {required this.isPrivate});

  /// With its port when the address names one, as the server shows it.
  final String host;

  /// The address can only lead to this machine or a private network.
  final bool isPrivate;

  /// Null when [raw] is not a full web address the server could use.
  static AiAddress? parse(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) return null;
    // A space or another character no host can hold.
    if (uri.host.contains('%')) return null;
    final isPrivate = _isPrivate(uri.host.toLowerCase());
    if (!uri.isScheme('https') && !(uri.isScheme('http') && isPrivate)) {
      return null;
    }
    return AiAddress._(uri.authority, isPrivate: isPrivate);
  }

  /// Whether two typed addresses are the same one, whatever slash they end
  /// with.
  static bool same(String? a, String? b) => _trimmed(a) == _trimmed(b);

  static String _trimmed(String? raw) =>
      (raw ?? '').trim().replaceFirst(RegExp(r'/+$'), '');

  static bool _isPrivate(String host) {
    final ip = InternetAddress.tryParse(host);
    if (ip == null) {
      return !host.contains('.') ||
          host.endsWith('.localhost') ||
          host.endsWith('.local') ||
          host.endsWith('.internal') ||
          host.endsWith('.home.arpa');
    }
    if (ip.isLoopback || ip.isLinkLocal) return true;
    final bytes = ip.rawAddress;
    if (ip.type == InternetAddressType.IPv6) return bytes[0] & 0xFE == 0xFC;
    return switch (bytes[0]) {
      10 => true,
      172 => bytes[1] & 0xF0 == 16,
      192 => bytes[1] == 168,
      // Tailscale and other carrier-grade ranges, not routed on the internet.
      100 => bytes[1] & 0xC0 == 64,
      _ => false,
    };
  }
}
