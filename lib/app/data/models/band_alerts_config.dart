const Map<String, String> bandAlertsSuggestedApps = {
  'com.whatsapp': 'WhatsApp',
  'org.telegram.messenger': 'Telegram',
  'com.snapchat.android': 'Snapchat',
  'com.google.android.gm': 'Gmail',
  'com.reddit.frontpage': 'Reddit',
  'com.linkedin.android': 'LinkedIn',
  'com.Slack': 'Slack',
  'com.google.android.apps.messaging': 'Messages',
};

class BandAlertsConfig {
  final bool enabled;
  final bool forwardCalls;

  /// Forward calls only. Holds only while calls are forwarded and no app is
  /// allowed; [copyWith] keeps it so.
  final bool callsOnly;
  final Set<String> allowedPackages;

  const BandAlertsConfig({
    this.enabled = false,
    this.forwardCalls = true,
    this.callsOnly = false,
    this.allowedPackages = const {},
  });

  bool get hasForwardingTarget => allowedPackages.isNotEmpty || callsOnly;

  bool get canSelectCallsOnly => forwardCalls && allowedPackages.isEmpty;

  bool needsNotificationListener() => allowedPackages.isNotEmpty;

  bool needsPhonePermission() => forwardCalls;

  BandAlertsConfig copyWith({
    bool? enabled,
    bool? forwardCalls,
    bool? callsOnly,
    Set<String>? allowedPackages,
  }) {
    final packages = callsOnly == true
        ? const <String>{}
        : (allowedPackages ?? this.allowedPackages);
    final forward = forwardCalls ?? this.forwardCalls;
    return BandAlertsConfig(
      enabled: enabled ?? this.enabled,
      forwardCalls: forward,
      callsOnly: (callsOnly ?? this.callsOnly) && forward && packages.isEmpty,
      allowedPackages: packages,
    );
  }
}
