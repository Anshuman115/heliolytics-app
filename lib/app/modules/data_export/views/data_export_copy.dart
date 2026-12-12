import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/modules/data_export/controllers/data_export_controller.dart';

/// The words the Data export screen puts around its numbers.
abstract final class DataExportCopy {
  static const String title = 'Export data';
  static const String separator = ' · ';
  static const String dash = '\u2014';
  static const String percent = '%';

  // Hero words and chips.
  static const String ready = 'Ready';
  static const String failedWord = 'Export failed';
  static const String packing = 'packing';
  static const String days = 'days';
  static const String percentWord = '%';

  // Hero subs.
  static const String failedNothing = 'Nothing was saved';
  static const String offlineSub = 'Export needs the cloud';

  // Range card.
  static const String rangeCaption = 'RANGE';
  static const String days7 = '7 d';
  static const String days14 = '14 d';
  static const String days30 = '30 d';
  static const String days90 = '90 d';
  static const String year1 = '1 y';
  static const String all = 'All';
  static const String custom = 'Custom';
  static const String packingCaption = 'PACKING';

  // The zip card.
  static const String includedCaption = 'INCLUDED';
  static const String tablesLine = 'Sleep, heart, stress, activity';
  static const String zipTitle = 'CSV · zip';

  // The custom sheet.
  static const String customRange = 'CUSTOM RANGE';
  static const String fromLabel = 'FROM';
  static const String toLabel = 'TO';
  static const String upToOneYear = 'Up to one year.';
  static const String useRange = 'Use range';

  // Custom range errors.
  static const String rangeFromAfterTo = 'From comes after to';
  static const String rangeFuture = 'To is in the future';
  static const String rangeOverOneYear = 'Up to one year';

  // Buttons.
  static const String export = 'Export';
  static const String cancel = 'Cancel';
  static const String share = 'Share';
  static const String saveToFiles = 'Save to files';
  static const String tryAgain = 'Try again';
  static const String retry = 'Retry';

  // Banners.
  static const String bannerFailed = 'Export failed';
  static const String bannerFailedSub = 'Cloud stopped answering';
  static const String bannerOffline = "You're offline";

  // Save and share results.
  static const String actionUnavailable = 'Not available on this phone yet';
  static const String actionFailed = "Couldn't save the export";
  static const String savedToast = 'Saved';

  /// `30 days`, or `All history` for the all preset.
  static String rangeLabel(ExportRange range, int days) => switch (range) {
    ExportRange.days7 => '7 days',
    ExportRange.days14 => '14 days',
    ExportRange.days30 => '30 days',
    ExportRange.days90 => '90 days',
    ExportRange.year1 => '1 year',
    ExportRange.all => 'All history',
    ExportRange.custom => '$days days',
  };

  /// `hl-export-30d.zip`; the all preset names `hl-export-all.zip`.
  static String fileName(ExportRange range, int days) => switch (range) {
    ExportRange.all => 'hl-export-all.zip',
    _ => 'hl-export-${days}d.zip',
  };

  /// `1 Nov – 30 Nov`, from the range day keys.
  static String heroSubForRange(String from, String to) =>
      '${dayShort(from)} – ${dayShort(to)}';

  /// `1 Nov`, the day part of a day key.
  static String dayShort(String dayKey) {
    final parts = dayKey.split('-');
    final month = int.tryParse(parts.length > 1 ? parts[1] : '');
    final day = int.tryParse(parts.length > 2 ? parts[2] : '');
    if (month == null || day == null || month < 1 || month > 12) {
      return dayKey;
    }
    return '$day ${_months[month - 1]}';
  }

  /// `62%`, the exporting hero word.
  static String percentValue(int value) => '$value$percent';

  /// `3 / 5 tables`, the exporting card counter.
  static String packedCounter(int done, int total) => '$done / $total tables';

  /// `30 days · 5 tables`, the exporting hero sub.
  static String exportingSub(int days, int tables) =>
      '$days days$separator$tables tables';

  /// `5 tables`, or `1 table`.
  static String tables(int count) => count == 1 ? '1 table' : '$count tables';

  /// `6.2 MB`, or the dash without a size.
  static String sizeExact(int? bytes) {
    if (bytes == null || bytes <= 0) return dash;
    return '${(bytes / 1000000).toStringAsFixed(1)} MB';
  }

  /// `5 tables · 6.2 MB`, the ready zip card line.
  static String zipLine(int tables, int? bytes) =>
      '${DataExportCopy.tables(tables)}$separator${sizeExact(bytes)}';

  /// Why a custom range cannot be used.
  static String customError(CustomRangeError error) => switch (error) {
    CustomRangeError.fromAfterTo => rangeFromAfterTo,
    CustomRangeError.future => rangeFuture,
    CustomRangeError.overOneYear => rangeOverOneYear,
  };

  /// Why saving or sharing the zip failed.
  static String actionMessage(ExportActionFailure failure) => switch (failure) {
    ExportActionFailure.unavailable => actionUnavailable,
    ExportActionFailure.failed => actionFailed,
  };

  /// The banner line for a failed save or share.
  static String shareFailed() => actionFailed;

  /// The capability failure the share sheet call reports.
  static String capabilityMessage(Object error) =>
      error is CapabilityUnavailable ? actionUnavailable : actionFailed;

  /// `30`, the picker hero number for a preset range.
  static String heroNumber(int days) => '$days';

  /// `62%`, the exporting hero number.
  static String packingNumber(int percent) => '$percent%';

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
}
