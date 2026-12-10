import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';

class HelioCloudBanner extends ConsumerWidget {
  const HelioCloudBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(apiConfiguredProvider).valueOrNull ?? true) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: HelioSpacing.lg),
      child: HelioSurfaceCard(
        onTap: () => Get.toNamed(Routes.settingsApi),
        padding: const EdgeInsets.all(HelioSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.cloud_off,
                  size: 20,
                  color: HelioColors.error,
                ),
                const SizedBox(width: HelioSpacing.sm),
                Expanded(
                  child: Text(
                    'CLOUD API REQUIRED',
                    style: HelioTypography.capsLabel.copyWith(
                      color: HelioColors.error,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: HelioSpacing.sm),
            Text(
              'Add your API URL and key in Settings → Cloud API before your '
              'first strap sync.',
              style: HelioTypography.bodyMuted,
            ),
            const SizedBox(height: HelioSpacing.sm),
            Text(
              'Tap to configure →',
              style: HelioTypography.capsLabel.copyWith(
                color: HelioColors.sleepBlue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
