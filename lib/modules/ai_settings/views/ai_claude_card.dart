// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_parts.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_settings_copy.dart';

/// How to read the same data from Claude on a computer.
class AiClaudeCard extends StatefulWidget {
  const AiClaudeCard({super.key});

  @override
  State<AiClaudeCard> createState() => _AiClaudeCardState();
}

class _AiClaudeCardState extends State<AiClaudeCard> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(
      const ClipboardData(text: AiSettingsCopy.claudeCommand),
    );
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return AiCard(
      children: [
        const AiText.title(AiSettingsCopy.claudeTitle),
        const AiText.body(AiSettingsCopy.claudeBody),
        Container(
          padding: const EdgeInsets.all(TdSize.sp12),
          decoration: BoxDecoration(
            color: colors.well,
            borderRadius: BorderRadius.circular(TdSize.rTile),
          ),
          child: Text(
            AiSettingsCopy.claudeCommand,
            style: TextStyle(
              fontFamily: TdFont.fontMono,
              fontSize: TdSize.fsSm,
              color: colors.ink,
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TdPill(
            label: _copied ? AiSettingsCopy.copied : AiSettingsCopy.copy,
            icon: _copied ? TdIcons.check : TdIcons.copy,
            tone: PillTone.well,
            size: PillSize.action,
            onTap: () => unawaited(_copy()),
          ),
        ),
      ],
    );
  }
}
