import 'package:flutter/material.dart';
import 'package:heliolytics/app/modules/shell/controllers/helio_nav_provider.dart';
import 'package:heliolytics/ui/components/helio_orb_bar.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';

class HelioBottomNav extends StatelessWidget {
  final HelioTab selected;
  final ValueChanged<HelioTab> onChanged;
  final VoidCallback onOrbTap;

  const HelioBottomNav({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.onOrbTap,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: HelioOrbButton.barPadding,
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 72,
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(36),
                border: Border.all(color: HelioColors.border),
              ),
              child: Row(
                children: [
                  for (final tab in HelioTab.values)
                    Expanded(child: _tab(tab)),
                ],
              ),
            ),
          ),
          const SizedBox(width: HelioSpacing.sm),
          HelioOrbButton(onTap: onOrbTap),
        ],
      ),
    );
  }

  Widget _tab(HelioTab tab) {
    final isSelected = tab == selected;
    final color = isSelected ? HelioColors.textPrimary : HelioColors.textMuted;
    return InkWell(
      onTap: () => onChanged(tab),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(tab.icon, size: 23, color: color),
          const SizedBox(height: HelioSpacing.xs),
          Text(
            tab.label,
            style: HelioTypography.navLabel.copyWith(
              color: color,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
