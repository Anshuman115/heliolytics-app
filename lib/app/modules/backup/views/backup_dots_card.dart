// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/backup/views/backup_copy.dart';

/// One cell of the 30-day grid.
enum BackupDot { none, saved, missed, pending, today }

/// The 30-day card: a caption row, the saved and missed dots, and the key.
///
/// The running state swaps the key for the tables packed so far; the restored
/// state hides it.
class BackupDotsCard extends StatelessWidget {
  const BackupDotsCard({
    super.key,
    required this.days,
    required this.caption,
    this.trailing,
    this.showKey = true,
    this.footnote,
    this.captionGap = TdSize.sp10,
    this.footnoteGap = TdSize.sp12,
  });

  /// The month's cells, oldest first.
  final List<BackupDot> days;

  final String caption;

  /// The caption row's right-hand word, e.g. `Keeps 7`.
  final String? trailing;

  final bool showKey;

  /// Replaces the key with one line, e.g. the tables packed so far.
  final String? footnote;

  final double captionGap;
  final double footnoteGap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(caption, style: _caption(colors)),
              if (trailing != null) Text(trailing!, style: _caption(colors)),
            ],
          ),
          SizedBox(height: captionGap),
          Wrap(
            spacing: TdSize.sp8,
            runSpacing: TdSize.sp8,
            children: [for (final day in days) _Dot(day: day)],
          ),
          if (showKey) ...[
            SizedBox(height: captionGap),
            const Row(
              spacing: TdSize.sp14,
              children: [
                _Key(label: BackupCopy.saved, kind: BackupDot.saved),
                _Key(label: BackupCopy.missed, kind: BackupDot.missed),
                _Key(label: BackupCopy.none, kind: BackupDot.none),
              ],
            ),
          ],
          if (footnote != null) ...[
            SizedBox(height: footnoteGap),
            Text(
              footnote!,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 15 / TdSize.fsSm,
              ),
            ),
          ],
        ],
      ),
    );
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

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.kind});

  final String label;
  final BackupDot kind;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp5,
      children: [
        _Dot(day: kind, size: 10),
        Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwRegular,
            color: colors.mut,
            height: 15 / TdSize.fsSm,
          ),
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.day, this.size = 20});

  final BackupDot day;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final fill = switch (day) {
      BackupDot.saved => colors.dg,
      BackupDot.missed => colors.dl,
      BackupDot.today => colors.ac,
      BackupDot.pending || BackupDot.none => null,
    };
    final border = switch (day) {
      BackupDot.pending => colors.acx,
      BackupDot.none => colors.dl,
      _ => null,
    };
    final dot = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: border == null ? null : Border.all(color: border),
      ),
    );
    if (day != BackupDot.today) return dot;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -TdSize.sp4,
            top: -TdSize.sp4,
            width: size + TdSize.sp8,
            height: size + TdSize.sp8,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: colors.ac),
              ),
            ),
          ),
          dot,
        ],
      ),
    );
  }
}
