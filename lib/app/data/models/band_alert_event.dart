/// Event types sent by the Android listeners; [wire] must match their strings.
enum BandAlertEventType {
  callRing('call_ring'),
  callEnd('call_end'),
  appNotification('app_notification'),
  unknown('');

  const BandAlertEventType(this.wire);

  final String wire;

  static BandAlertEventType fromWire(String? wire) => values.firstWhere(
    (t) => t.wire == wire && t != unknown,
    orElse: () => unknown,
  );
}

/// Phone or app notification event from Android. Map keys match the Kotlin
/// producers (`BandAlertsNotificationListener`, `BandAlertsPhoneMonitor`).
class BandAlertEvent {
  final BandAlertEventType type;
  final String? packageId;
  final int? notificationId;
  final String? title;
  final String? body;
  final String? callerName;
  final String? callerNumber;

  const BandAlertEvent({
    required this.type,
    this.packageId,
    this.notificationId,
    this.title,
    this.body,
    this.callerName,
    this.callerNumber,
  });

  factory BandAlertEvent.fromMap(Map<dynamic, dynamic> map) => BandAlertEvent(
    type: BandAlertEventType.fromWire(map['type'] as String?),
    packageId: map['package'] as String?,
    notificationId: (map['id'] as num?)?.toInt(),
    title: map['title'] as String?,
    body: map['body'] as String?,
    callerName: map['callerName'] as String?,
    callerNumber: map['callerNumber'] as String?,
  );
}
