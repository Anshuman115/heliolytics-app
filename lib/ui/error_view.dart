import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/app/routes.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/api/error_messages.dart';
import 'package:heliolytics/api/metrics_api_transport.dart';
import 'package:heliolytics/api/api_endpoint_policy.dart';
import 'package:heliolytics/api/api_key.dart';

class ErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;

  const ErrorView({
    super.key,
    required this.error,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final msg = friendlyError(error);
    final needsSettings = error is ApiNotConfigured ||
        error is ApiEndpointException ||
        error is ApiKeyFormatException ||
        (error is MetricsApiException &&
            const {
              MetricsApiFailureType.unauthorized,
              MetricsApiFailureType.forbidden,
              MetricsApiFailureType.notFound,
              MetricsApiFailureType.redirect,
            }.contains((error as MetricsApiException).type));

    return Padding(
      padding: const EdgeInsets.all(HelioSpacing.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off, size: 48, color: theme.colorScheme.error),
          const SizedBox(height: HelioSpacing.lg),
          Text('Could not load data', style: theme.textTheme.titleMedium),
          const SizedBox(height: HelioSpacing.sm),
          Text(msg, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
          const SizedBox(height: HelioSpacing.xl),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
          if (needsSettings) ...[
            const SizedBox(height: HelioSpacing.sm),
            OutlinedButton.icon(
              onPressed: () => context.push(Routes.settingsApi),
              icon: const Icon(Icons.settings),
              label: const Text('Cloud API settings'),
            ),
          ],
        ],
      ),
    );
  }
}
