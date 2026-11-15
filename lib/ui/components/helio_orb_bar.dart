import 'package:flutter/material.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';

class HelioOrbBar extends StatelessWidget {
  final VoidCallback? onOrbTap;

  const HelioOrbBar({super.key, this.onOrbTap});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: HelioOrbButton.barPadding,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [HelioOrbButton(onTap: onOrbTap)],
      ),
    );
  }
}

class HelioOrbButton extends StatelessWidget {
  final VoidCallback? onTap;

  const HelioOrbButton({super.key, this.onTap});

  static const barPadding = EdgeInsets.fromLTRB(
    HelioSpacing.lg,
    0,
    HelioSpacing.lg,
    HelioSpacing.sm,
  );

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      height: 72,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(32),
          side: const BorderSide(color: Color(0x443F3A89)),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(32),
          ),
          child: Center(
            child: Container(
              width: 38,
              height: 38,
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: HelioColors.sleepBlue, width: 1.5),
              ),
              child: ClipOval(
                child: Transform.scale(
                  scale: 1.55,
                  child: Image.asset(
                    'assets/images/logo.png',
                    width: 38,
                    height: 38,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
