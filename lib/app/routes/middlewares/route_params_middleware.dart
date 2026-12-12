import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/api/api_path.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Where the route must go instead of itself when one of its params is
/// malformed, or null to stay.
///
/// [pattern] is the page's own route pattern, so a path param is only read
/// from the segment that holds `:dayKey` or `:id`. A present day key must be a
/// real calendar day and a present id must be a valid opaque id; missing
/// params stay allowed because the bindings default the day to IST today.
String? routeParamRedirect(String pattern, String route) {
  final withoutFragment = route.split('#').first;
  final queryStart = withoutFragment.indexOf('?');
  final rawPath = queryStart < 0
      ? withoutFragment
      : withoutFragment.substring(0, queryStart);
  final rawQuery = queryStart < 0
      ? ''
      : withoutFragment.substring(queryStart + 1);
  final patternSegments = pattern.split('/');
  final List<String> routeSegments;
  final Map<String, String> query;
  try {
    routeSegments = [
      for (final segment in rawPath.split('/')) Uri.decodeComponent(segment),
    ];
    query = rawQuery.isEmpty
        ? const <String, String>{}
        : Uri.splitQueryString(rawQuery);
  } on ArgumentError {
    AppLogger.instance.log('route param rejected: $pattern');
    return Routes.home;
  }

  String? param(String name) {
    final fromQuery = query[name];
    if (fromQuery != null) return fromQuery;
    final marker = ':$name';
    for (var i = 0; i < patternSegments.length; i++) {
      if (patternSegments[i] == marker && i < routeSegments.length) {
        return routeSegments[i];
      }
    }
    return null;
  }

  final dayKey = param(Routes.dayKeyParam);
  if (dayKey != null) {
    try {
      dayKeyToDate(dayKey);
    } on FormatException {
      AppLogger.instance.log('route param rejected: $pattern');
      return Routes.home;
    }
  }
  final id = param(Routes.idParam);
  if (id != null && !ApiPath.isValidId(id)) {
    AppLogger.instance.log('route param rejected: $pattern');
    return Routes.home;
  }
  return null;
}

/// Applies [routeParamRedirect] to the page built from [pattern].
class RouteParamsMiddleware extends GetMiddleware {
  RouteParamsMiddleware(this.pattern);

  final String pattern;

  @override
  RouteSettings? redirect(String? route) {
    final target = routeParamRedirect(pattern, route ?? Routes.home);
    return target == null ? null : RouteSettings(name: target);
  }
}
