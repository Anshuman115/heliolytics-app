enum DumpStatus { ok, empty, rejected, unknown }

extension DumpStatusX on DumpStatus {
  String get label => switch (this) {
    DumpStatus.ok => 'ok',
    DumpStatus.empty => 'empty',
    DumpStatus.rejected => 'rejected',
    DumpStatus.unknown => 'unknown',
  };
}
