import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/health/day_top_bar.dart';
import 'package:heliolytics/ui/components/helio_profile_badge.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:heliolytics/app/data/services/sync/sync_status_provider.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';

class HomeTopBar extends ConsumerWidget {
  final String dayKey;

  const HomeTopBar({super.key, required this.dayKey});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(onboardingProvider).profile?.name;
    final battery = ref.watch(syncStatusProvider).valueOrNull?.batteryPercent;
    final day = ref.watch(dayBundleProvider(dayKey)).valueOrNull?.day;
    final connected = ref.watch(bandSessionProvider).isConnected;
    final load = day?.trainingLoad;

    return DayTopBar(
      dayKey: dayKey,
      emphasize: true,
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          HelioProfileBadge(
            label: initials(name),
            onTap: () => Get.toNamed(Routes.profileView),
          ),
          if (load != null) ...[
            const SizedBox(width: 6),
            Text(
              load.toStringAsFixed(1),
              style: const TextStyle(
                color: HelioColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
      actions: [
        if (battery != null) ...[
          Text(
            '$battery%',
            style: const TextStyle(
              fontSize: 14,
              color: HelioColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 10),
          Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.watch_outlined, size: 30, color: HelioColors.textPrimary),
              if (connected)
                Positioned(
                  right: -2,
                  top: 1,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: HelioColors.optimalGreen,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

}
