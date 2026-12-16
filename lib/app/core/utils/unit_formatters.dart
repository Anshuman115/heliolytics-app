import 'package:intl/intl.dart';

const double _cmPerInch = 2.54;
const double _kgPerLb = 0.45359237;
const double mPerMile = 1609.344;

/// The units line of the Preferences screen's UNITS section.
String unitsSummary({required bool imperial}) =>
    imperial ? 'ft · lb · mi' : 'cm · kg · km';

/// The profile height in the given units: `178 cm` or `5′10″`.
String formatHeight(double? cm, {required bool imperial}) {
  if (cm == null) return '—';
  if (!imperial) return '${_whole(cm)} cm';
  final totalInches = (cm / _cmPerInch).round();
  return '${totalInches ~/ 12}′${totalInches % 12}″';
}

/// The profile weight in the given units: `72 kg` or `159 lb`.
String formatWeight(double? kg, {required bool imperial}) {
  if (kg == null) return '—';
  return imperial ? '${(kg / _kgPerLb).round()} lb' : '${_whole(kg)} kg';
}

/// A distance in metres in the given units: `4.2 km` or `2.6 mi`.
String formatDistance(double? metres, {required bool imperial}) {
  if (metres == null) return '—';
  final value = imperial ? metres / mPerMile : metres / 1000;
  return '${value.toStringAsFixed(1)} ${imperial ? 'mi' : 'km'}';
}

/// The phone clock in the chosen time format: `22:58` or `10:58 pm`.
/// [padHour] false draws the 24 h hour without its leading zero: `6:44`.
String formatClock(
  DateTime now, {
  required bool hour24,
  bool padHour = true,
}) {
  if (hour24) return DateFormat(padHour ? 'HH:mm' : 'H:mm').format(now);
  return DateFormat('h:mm a').format(now).toLowerCase();
}

/// A plan time carried as local `HH:MM`, in the chosen time format.
String formatPlanClock(String? hhmm, {required bool hour24}) {
  final parts = (hhmm ?? '').split(':');
  if (parts.length != 2) return '—';
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return '—';
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return '—';
  return formatClock(DateTime(2000, 1, 1, hour, minute), hour24: hour24);
}

String _whole(double value) => '${value.round()}';
