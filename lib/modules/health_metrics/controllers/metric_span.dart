/// The ranges a page draws from the 30 days its day read already holds.
enum MetricSpan {
  day(1),
  week(7),
  month(30);

  const MetricSpan(this.days);

  final int days;
}
