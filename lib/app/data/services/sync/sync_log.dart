import 'package:heliolytics/app/core/logging/app_logger.dart';

void syncLog(String message, {Object? error}) =>
    AppLogger.instance.log(message, tag: 'sync', error: error);
