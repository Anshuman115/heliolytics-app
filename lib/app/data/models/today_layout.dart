/// One Today card the user can pin under the top card or hide.
///
/// The recovery hero is the top card: it is always first and cannot be
/// pinned, hidden or moved. The values are in the order the rest of the
/// cards follow by time of day.
enum TodayCardId {
  sleep,
  load,
  body,
  stress,
  day;

  static TodayCardId? fromWire(String value) {
    for (final id in values) {
      if (id.name == value) return id;
    }
    return null;
  }
}

/// The phone's Today layout: the cards pinned under the top card, in order,
/// and the cards hidden from the page.
class TodayLayout {
  const TodayLayout({this.pinned = const [], this.hidden = const []});

  /// At most two cards sit under the top card.
  static const int maxPinned = 2;

  final List<TodayCardId> pinned;
  final List<TodayCardId> hidden;

  bool isPinned(TodayCardId id) => pinned.contains(id);

  bool isHidden(TodayCardId id) => hidden.contains(id);

  bool get allHidden => TodayCardId.values.every(hidden.contains);

  /// The cards shown below the top card, in their usual order.
  List<TodayCardId> get shown => [
    for (final id in TodayCardId.values)
      if (!hidden.contains(id)) id,
  ];

  /// The same layout with unknown repeats, unknown ids and pinned/hidden
  /// overlaps removed. A pinned card always shows.
  TodayLayout normalized() {
    final seenPinned = <TodayCardId>{};
    final cleanPinned = <TodayCardId>[];
    for (final id in pinned) {
      if (seenPinned.length >= maxPinned) break;
      if (!seenPinned.add(id)) continue;
      cleanPinned.add(id);
    }
    final seenHidden = <TodayCardId>{};
    final cleanHidden = <TodayCardId>[
      for (final id in hidden)
        if (!seenPinned.contains(id) && seenHidden.add(id)) id,
    ];
    return TodayLayout(pinned: cleanPinned, hidden: cleanHidden);
  }

  /// Reads the two stored comma-separated lists. Unknown ids and junk are
  /// dropped.
  factory TodayLayout.decode({String? pinned, String? hidden}) {
    List<TodayCardId> parse(String? value) => [
      for (final part in (value ?? '').split(','))
        if (TodayCardId.fromWire(part.trim()) case final id?) id,
    ];
    return TodayLayout(
      pinned: parse(pinned),
      hidden: parse(hidden),
    ).normalized();
  }

  String get pinnedValue => pinned.map((id) => id.name).join(',');

  String get hiddenValue => hidden.map((id) => id.name).join(',');
}
