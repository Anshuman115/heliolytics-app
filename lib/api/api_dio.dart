import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/core/logging/app_logger.dart';

final apiDioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 30),
      // 5xx still throws; 4xx reaches the callers, which map it themselves.
      validateStatus: (code) => code != null && code < 500,
    ),
  );
  dio.interceptors.add(AppLogger.instance.httpLogInterceptor);
  return dio;
});
