import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/app/core/utils/error_messages.dart';
import 'package:heliolytics/ui/components/helio_empty_state.dart';

class ErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;

  const ErrorView({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final friendly = friendlyError(error);
    return HelioEmptyState(
      icon: Icons.cloud_off,
      title: 'Could not load data',
      message: friendly.message,
      actionLabel: 'Retry',
      onAction: onRetry,
      secondaryActionLabel: friendly.needsSettings
          ? 'Cloud API settings'
          : null,
      onSecondaryAction: () => Get.toNamed(Routes.settingsApi),
    );
  }
}
