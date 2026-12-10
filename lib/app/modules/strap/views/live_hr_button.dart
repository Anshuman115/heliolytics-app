import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/modules/strap/controllers/live_hr_provider.dart';

class LiveHrButton extends ConsumerWidget {
  final LiveHrState live;

  const LiveHrButton({super.key, required this.live});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (live.isConnecting) {
      return const Padding(
        padding: EdgeInsets.only(right: HelioSpacing.md),
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: HelioColors.restingHr,
          ),
        ),
      );
    }

    final isLive = live.isLive;
    final isMonitoring = live.isMonitoring;
    return GestureDetector(
      onTap: () async {
        final notifier = ref.read(liveHrProvider.notifier);
        if (isMonitoring) {
          await notifier.stopMonitoring();
          return;
        }
        await notifier.startMonitoring();
        final error = ref.read(liveHrProvider).errorMessage;
        if (error != null && context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(error)));
        }
      },
      child: Padding(
        padding: const EdgeInsets.only(right: HelioSpacing.md),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(
            horizontal: HelioSpacing.sm,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            color: isLive
                ? HelioColors.restingHr.withValues(alpha: 0.18)
                : HelioColors.surfaceElevated,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isLive ? HelioColors.restingHr : HelioColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isLive ? Icons.favorite : Icons.favorite_border,
                size: 13,
                color: isLive ? HelioColors.restingHr : HelioColors.textMuted,
              ),
              const SizedBox(width: 4),
              Text(
                isLive
                    ? 'LIVE'
                    : (isMonitoring ? 'STOP HR' : 'START HR'),
                style: HelioTypography.capsLabel.copyWith(
                  fontSize: 10,
                  color: isLive
                      ? HelioColors.restingHr
                      : HelioColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
