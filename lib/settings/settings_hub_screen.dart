import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/sync/session_state.dart';
import 'package:heliolytics/core/constants.dart';
import 'package:heliolytics/sync/sync_orchestrator.dart';
import 'package:heliolytics/api/error_messages.dart';
import 'package:heliolytics/api/config/helio_cloud_banner.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/sync/sync_status_provider.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';
import 'package:heliolytics/settings/settings_account_tile.dart';
import 'package:heliolytics/strap/health_config/strap_health_card.dart';
import 'package:heliolytics/settings/device_status_card.dart';
import 'package:heliolytics/settings/settings_menu_list.dart';
import 'package:heliolytics/api/config/api_config_storage.dart';

class SettingsHubScreen extends ConsumerWidget {
  const SettingsHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(syncOrchestratorProvider);
    final apiReady = ref.watch(apiConfiguredProvider);
    final statusAsync = ref.watch(syncStatusProvider);
    final status = statusAsync.valueOrNull;
    final profile = ref.watch(onboardingProvider).profile;
    final busy = _isBusy(snap.state);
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
              shellContentBottomPadding,
            ),
            children: [
              apiReady.when(
                data: (ok) =>
                    ok ? const SizedBox.shrink() : const HelioCloudBanner(),
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),
              DeviceStatusCard(
                state: snap.state,
                battery: battery,
                lastSynced: status?.lastSyncedAt,
                busy: busy,
                onSync: () => _sync(context, ref),
                onUpload: () => _upload(ref, context),
                onScan: () => context.push('/setup/bluetooth'),
              ),
              if (statusAsync.hasError) ...[
                const SizedBox(height: HelioSpacing.xs),
                Text(
                  'Sync status unavailable: ${statusAsync.error}',
                  style: const TextStyle(color: Colors.orange),
                ),
              ],
              const SizedBox(height: HelioSpacing.md),
              const StrapHealthCard(),
              const SizedBox(height: HelioSpacing.md),
              SettingsAccountTile(
                profile: profile,
                onTap: () => context.push('/profile/view'),
              ),
              const SizedBox(height: HelioSpacing.xl),
              const SettingsMenuList(),
            ],
          ),
        ),
      ],
    );
  }

  bool _isBusy(SessionState state) =>
      state == SessionState.fetching ||
      state == SessionState.connecting ||
      state == SessionState.authenticating;

  Future<void> _sync(BuildContext context, WidgetRef ref) async {
    if (!await ref.read(syncOrchestratorProvider.notifier).hasSavedMac()) {
      if (!context.mounted) return;
      await context.push('/setup/bluetooth');
      return;
    }
    await ref.read(syncOrchestratorProvider.notifier).connect();
  }

  Future<void> _upload(WidgetRef ref, BuildContext context) async {
    try {
      await ref.read(syncOrchestratorProvider.notifier).retryLastUpload();
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Upload complete')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(friendlyError(e))));
      }
    }
  }
}
