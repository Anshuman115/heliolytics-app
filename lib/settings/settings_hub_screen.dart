import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/sync/sync_committer.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator.dart';
import 'package:heliolytics/app/core/utils/error_messages.dart';
import 'package:heliolytics/ui/components/helio_cloud_banner.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/app/data/services/sync/sync_status_provider.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';
import 'package:heliolytics/settings/settings_account_tile.dart';
import 'package:heliolytics/app/modules/strap/views/strap_health_card.dart';
import 'package:heliolytics/settings/device_status_card.dart';
import 'package:heliolytics/settings/settings_menu_list.dart';

class SettingsHubScreen extends ConsumerWidget {
  const SettingsHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusAsync = ref.watch(syncStatusProvider);
    final status = statusAsync.valueOrNull;
    final profile = ref.watch(onboardingProvider).profile;
    final battery = status?.batteryPercent;

    return Column(
      children: [
        const HelioTopBar(title: 'More', safeTop: false),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              HelioSpacing.lg,
              HelioSpacing.lg,
              HelioSpacing.lg,
              HelioSpacing.shellContentBottomPadding,
            ),
            children: [
              const HelioCloudBanner(),
              DeviceStatusCard(
                battery: battery,
                lastSynced: status?.lastSyncedAt,
                onSync: () => _sync(context, ref),
                onUpload: () => _upload(ref, context),
                onScan: () => Get.toNamed(SetupWizard.first),
              ),
              if (statusAsync.hasError) ...[
                const SizedBox(height: HelioSpacing.xs),
                Text(
                  'Sync status unavailable: '
                  '${friendlyError(statusAsync.error!).message}',
                  style: const TextStyle(color: HelioColors.tierCaution),
                ),
              ],
              const SizedBox(height: HelioSpacing.md),
              const StrapHealthCard(),
              const SizedBox(height: HelioSpacing.md),
              SettingsAccountTile(
                profile: profile,
                onTap: () => Get.toNamed(Routes.profileView),
              ),
              const SizedBox(height: HelioSpacing.xl),
              const SettingsMenuList(),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _sync(BuildContext context, WidgetRef ref) async {
    if (!await ref.read(authKeyStorageProvider).hasMac()) {
      if (!context.mounted) return;
      await Get.toNamed(SetupWizard.first);
      return;
    }
    await ref.read(syncOrchestratorProvider.notifier).connect();
  }

  Future<void> _upload(WidgetRef ref, BuildContext context) async {
    final outcome = await ref
        .read(syncOrchestratorProvider.notifier)
        .retryLastUpload();
    if (!context.mounted) return;
    final message = switch (outcome) {
      Uploaded() => 'Upload complete',
      UploadFailed(:final message) => message,
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}
