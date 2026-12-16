import 'package:heliolytics/app/core/utils/unit_formatters.dart';
import 'package:heliolytics/app/data/models/display_prefs.dart';
import 'package:heliolytics/app/data/services/profile/display_prefs_service.dart';

/// The choices from Preferences, applied where the app draws a time, a size
/// or a week. Each call reads the shared [DisplayPrefsService], so inside an
/// `Obx` the widget redraws when a choice changes. Without the service (a
/// test that did not register one) the defaults apply: 24 h, metric, Monday.

/// True when the clock draws 24 h.
bool displayHour24() => DisplayPrefsService.maybe?.hour24.value ?? true;

/// True when sizes draw in feet, pounds and miles.
bool displayImperial() {
  final service = DisplayPrefsService.maybe;
  if (service == null) return false;
  return service.units.value == UnitSystem.imperial;
}

/// The `DateTime.monday` to `DateTime.sunday` number of the week's first day.
int displayWeekStartDay() =>
    DisplayPrefsService.maybe?.weekStart.value.weekday ?? DateTime.monday;

/// [wall], already on the wall clock to draw, in the chosen format: `22:58`
/// or `10:58 pm`. [padHour] false draws 24 h without a leading zero.
String formatWallClock(DateTime wall, {bool padHour = true}) =>
    formatClock(wall, hour24: displayHour24(), padHour: padHour);

/// The profile height in the chosen units.
String displayHeight(double? cm) =>
    formatHeight(cm, imperial: displayImperial());

/// The profile weight in the chosen units.
String displayWeight(double? kg) =>
    formatWeight(kg, imperial: displayImperial());

/// A distance in metres in the chosen units, one decimal: `4.2 km`.
String displayDistance(double? metres) =>
    formatDistance(metres, imperial: displayImperial());

/// The unit word a distance carries: `km` or `mi`.
String distanceUnitLabel() => displayImperial() ? 'mi' : 'km';

/// The unit word a weight carries: `kg` or `lb`.
String weightUnitLabel() => displayImperial() ? 'lb' : 'kg';

/// [kg] in the chosen weight unit.
double weightInChosenUnit(double kg) =>
    displayImperial() ? kg / kgPerLb : kg;

/// [km] in the chosen distance unit.
double distanceInChosenUnit(double km) =>
    displayImperial() ? km * 1000 / mPerMile : km;

/// [letters] (Monday first) turned so the chosen first day leads.
List<T> weekOrdered<T>(List<T> mondayFirst) {
  final shift = (displayWeekStartDay() - DateTime.monday) % 7;
  return [...mondayFirst.skip(shift), ...mondayFirst.take(shift)];
}
