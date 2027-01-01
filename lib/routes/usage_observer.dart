import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'package:heliolytics/data/services/app/usage_service.dart';
import 'package:heliolytics/routes/app_pages.dart';

/// Tells [UsageService] which page is on top, by its route pattern. Dialogs
/// and sheets that are not routes of their own do not count.
class UsageObserver extends NavigatorObserver {
  UsageObserver(this._usage);

  final UsageService _usage;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _open(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _open(newRoute);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) _open(previousRoute);
  }

  void _open(Route<dynamic>? route) {
    final name = route?.settings.name;
    if (route is! PageRoute || name == null) return;
    final pattern = patternOf(name);
    if (pattern != null) _usage.openScreen(pattern);
  }

  /// `/night/:dayKey` for `/night/2026-11-30`, or null for an unknown route.
  /// `Get.routeTree` does not serve here: its match carries the real path.
  static String? patternOf(String name) {
    final path = Uri.parse(name).path;
    return AppPages.pages
        .firstWhereOrNull((page) => page.path.regex.hasMatch(path))
        ?.name;
  }
}
