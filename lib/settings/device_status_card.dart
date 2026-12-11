import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/components/settings_action_button.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_radii.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';

class DeviceStatusCard extends ConsumerWidget {
  const DeviceStatusCard({
    super.key,
    required this.battery,
    required this.lastSynced,
    required this.onSync,
    required this.onUpload,
    required this.onScan,
    required this.onOpen,
  });

  final int? battery;
  final DateTime? lastSynced;
  final VoidCallback onSync;
  final VoidCallback onUpload;
  final VoidCallback onScan;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final band = ref.watch(bandSessionProvider);
    final syncError = ref.watch(syncOrchestratorProvider);
    // Busy comes from the sync run, which outlives the strap lease during an
    // upload.
    final run = ref.watch(syncRunProvider);
    // Treated as present until storage has been read.
    final hasKey = ref.watch(authKeyStatusProvider).valueOrNull ?? true;
    final syncing = run.isRunning;
    final (label, color) = _status(
      band: band,
      hasKey: hasKey,
      syncFailed: syncError != null,
      syncing: syncing,
      uploading: run.isUploading,
    );

    return HelioSurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          InkWell(
            onTap: onOpen,
            borderRadius: BorderRadius.circular(HelioRadii.card),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                HelioSpacing.lg,
                HelioSpacing.lg,
                HelioSpacing.md,
                HelioSpacing.md,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: HelioSpacing.xs),
                            Text(
                              label.toUpperCase(),
                              style: HelioTypography.capsLabel.copyWith(
                                color: color,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: HelioSpacing.sm),
                        Text(
                          'Helio strap',
                          style: HelioTypography.body.copyWith(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: HelioSpacing.xs),
                        Text(
                          lastSynced == null
                              ? 'Ready to connect'
                              : _syncAgo(lastSynced!),
                          style: HelioTypography.bodyMuted,
                        ),
                        if (syncError != null) ...[
                          const SizedBox(height: HelioSpacing.xs),
                          Text(
                            syncError,
                            style: HelioTypography.bodyMuted.copyWith(
                              color: HelioColors.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: HelioSpacing.md),
                        _batteryChip(),
                      ],
                    ),
                  ),
                  const SizedBox(width: HelioSpacing.sm),
                  SizedBox(
                    width: 116,
                    height: 116,
                    child: Image.asset(
                      'assets/images/helio_strap.png',
                      fit: BoxFit.contain,
                      semanticLabel: 'Helio strap',
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              HelioSpacing.md,
              0,
              HelioSpacing.md,
              HelioSpacing.md,
            ),
            child: Row(
              children: [
                Expanded(
                  child: SettingsActionButton(
                    icon: Icons.sync,
                    label: syncing
                        ? (run.isUploading ? 'UPLOADING' : 'SYNCING')
                        : 'SYNC',
                    color: HelioColors.textPrimary,
                    loading: syncing,
                    onTap: syncing ? null : onSync,
                  ),
                ),
                const SizedBox(width: HelioSpacing.sm),
                Expanded(
                  child: SettingsActionButton(
                    icon: Icons.cloud_upload_outlined,
                    label: 'UPLOAD',
                    color: HelioColors.textPrimary,
                    onTap: syncing ? null : onUpload,
                  ),
                ),
                const SizedBox(width: HelioSpacing.sm),
                Expanded(
                  child: SettingsActionButton(
                    icon: Icons.bluetooth_searching,
                    label: 'SCAN',
                    color: HelioColors.textPrimary,
                    onTap: onScan,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static (String, Color) _status({
    required BandSessionSnapshot band,
    required bool hasKey,
    required bool syncFailed,
    required bool syncing,
    required bool uploading,
  }) {
    if (!hasKey) return ('Auth key required', HelioColors.textMuted);
    if (syncFailed) return ('Sync error', HelioColors.error);
    if (uploading) return ('Uploading data…', HelioColors.recoveryMid);
    if (band.isConnecting) return ('Connecting…', HelioColors.recoveryMid);
    if (syncing) return ('Syncing data…', HelioColors.recoveryMid);
    if (band.isConnected) return ('Connected', HelioColors.optimalGreen);
    return ('Ready to sync', HelioColors.textMuted);
  }

  Widget _batteryChip() => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: HelioSpacing.sm,
      vertical: HelioSpacing.xs,
    ),
    decoration: BoxDecoration(
      color: HelioColors.surfaceElevated,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.battery_5_bar,
          size: 16,
          color: battery == null
              ? HelioColors.textMuted
              : HelioColors.optimalGreen,
        ),
        const SizedBox(width: HelioSpacing.xs),
        Text(
          battery == null ? 'Battery unknown' : '$battery% battery',
          style: HelioTypography.bodyMuted.copyWith(fontSize: 12),
        ),
      ],
    ),
  );
}

String _syncAgo(DateTime at) {
  final diff = DateTime.now().difference(at);
  if (diff.inMinutes < 1) return 'Synced just now';
  if (diff.inHours < 1) return 'Synced ${diff.inMinutes}m ago';
  if (diff.inHours < 24) return 'Synced ${diff.inHours}h ago';
  return 'Synced ${diff.inDays}d ago';
}
