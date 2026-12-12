// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/data_export/controllers/data_export_controller.dart';
import 'package:heliolytics/app/modules/data_export/views/data_export_copy.dart';

/// The custom range sheet over the Data export page: FROM and TO pickers,
/// the 30-day dots, the one-year line and Use range.
class DataExportCustomSheet extends StatelessWidget {
  const DataExportCustomSheet({super.key, required this.controller});

  final DataExportController controller;

  Future<void> _pick(BuildContext context, {required bool from}) async {
    final current = from
        ? controller.customFrom.value
        : controller.customTo.value;
    DateTime initial;
    try {
      initial = dayKeyToDate(current);
    } on FormatException {
      initial = dayKeyToDate(controller.to);
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.utc(2000, 1, 1),
      lastDate: dayKeyToDate(controller.to),
    );
    if (picked == null) return;
    final key = dayKeyFor(picked);
    if (from) {
      controller.setCustomFrom(key);
    } else {
      controller.setCustomTo(key);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final error = controller.customRangeError;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.closeCustomRange,
            child: Container(color: colors.ink.withValues(alpha: 0.45)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            height: 392,
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp22,
              TdSize.sp14,
              TdSize.sp22,
              TdSize.sp20,
            ),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(TdSize.rCard),
                bottom: Radius.circular(TdSize.rScreen),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: TdGrabHandle(),
                ),
                const SizedBox(height: TdSize.sp12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(DataExportCopy.customRange, style: _caption(colors)),
                    Text(_daysLabel(), style: _caption(colors)),
                  ],
                ),
                const SizedBox(height: TdSize.sp12),
                Row(
                  spacing: TdSize.sp16,
                  children: [
                    Expanded(
                      child: _DateField(
                        label: DataExportCopy.fromLabel,
                        value: DataExportCopy.dayShort(
                          controller.customFrom.value,
                        ),
                        onTap: () => _pick(context, from: true),
                      ),
                    ),
                    Expanded(
                      child: _DateField(
                        label: DataExportCopy.toLabel,
                        value: DataExportCopy.dayShort(
                          controller.customTo.value,
                        ),
                        onTap: () => _pick(context, from: false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: TdSize.sp12),
                Wrap(
                  spacing: TdSize.sp8,
                  runSpacing: TdSize.sp8,
                  children: [
                    for (var i = 0; i < 29; i++)
                      const TdDot(kind: DotKind.good, size: TdSize.sp20),
                    const TdDot(kind: DotKind.today, size: TdSize.sp20),
                  ],
                ),
                const SizedBox(height: TdSize.sp12),
                Text(
                  error == null
                      ? DataExportCopy.upToOneYear
                      : DataExportCopy.customError(error),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 15 / TdSize.fsSm,
                  ),
                ),
                const Spacer(),
                TdButton(
                  label: DataExportCopy.useRange,
                  icon: TdIcons.check,
                  disabled: !controller.customRangeValid,
                  onPressed: controller.useCustomRange,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _daysLabel() {
    final days = _inclusiveDays(
      controller.customFrom.value,
      controller.customTo.value,
    );
    return DataExportCopy.rangeLabel(
      ExportRange.custom,
      days <= 0 ? controller.rangeDays : days,
    );
  }

  int _inclusiveDays(String from, String to) {
    try {
      return dayKeyToDate(to).difference(dayKeyToDate(from)).inDays + 1;
    } on FormatException {
      return 0;
    }
  }

  TextStyle _caption(TdColors colors) => TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsCaption,
    fontWeight: TdWeight.fwMedium,
    color: colors.mut,
    letterSpacing: TdSize.lsCaps,
    height: 14 / TdSize.fsCaption,
  );
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(bottom: TdSize.sp6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp4,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwMedium,
                color: colors.mut,
                letterSpacing: TdSize.lsCaps,
                height: 14 / TdSize.fsCaption,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsH3,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 28 / TdSize.fsH3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
