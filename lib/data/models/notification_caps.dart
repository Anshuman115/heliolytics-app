class NotificationCaps {
  final int version;
  final bool supportsPictures;
  final bool supportsNotificationKey;

  const NotificationCaps({
    this.version = 4,
    this.supportsPictures = false,
    this.supportsNotificationKey = false,
  });

  static const v4 = NotificationCaps();
}
