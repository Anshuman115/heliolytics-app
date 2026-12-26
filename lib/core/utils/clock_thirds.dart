/// The four clock times under a night's chart: [start], the two real thirds
/// and [end]. Empty when the span has no length.
List<DateTime> clockThirds(DateTime start, DateTime end) {
  final span = end.difference(start).inSeconds;
  if (span <= 0) return const [];
  return [
    start,
    start.add(Duration(seconds: span ~/ 3)),
    start.add(Duration(seconds: span * 2 ~/ 3)),
    end,
  ];
}
