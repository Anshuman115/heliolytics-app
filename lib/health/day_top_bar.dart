import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/health/data/selected_day_provider.dart';
import 'package:heliolytics/ui/components/helio_date_nav.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/ui/day_picker.dart';
import 'package:heliolytics/ui/formatters.dart';

class DayTopBar extends ConsumerWidget implements PreferredSizeWidget {
  const DayTopBar({
    super.key,
    required this.dayKey,
    this.onDayChanged,
    this.showBack = false,
    this.safeTop = false,
    this.leading,
    this.actions = const [],
    this.emphasize = false,
  });

  final String dayKey;
  final ValueChanged<String>? onDayChanged;
  final bool showBack;
  final bool safeTop;
  final Widget? leading;
  final List<Widget> actions;
  final bool emphasize;

  @override
  Size get preferredSize => Size.fromHeight(safeTop ? 84 : 60);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void change(String day) {
      selectDay(ref, day);
      onDayChanged?.call(day);
    }

    void step(int delta) {
      final next = stepDayKey(dayKey, delta);
      if (next != null) change(next);
    }
    final nextDay = stepDayKey(dayKey, 1);

    return HelioTopBar(
      safeTop: safeTop,
      showBack: showBack,
      onBack: () => context.pop(),
      leading: leading,
      actions: actions,
      center: HelioDateNav(
        label: formatNavDayLabel(dayKey),
        onPrev: () => step(-1),
        onNext: nextDay == null ? null : () => change(nextDay),
        emphasize: emphasize,
        onDateTap: () async {
          final selected = await pickDay(context, dayKey: dayKey);
          if (selected != null && context.mounted) change(selected);
        },
      ),
    );
  }
}
