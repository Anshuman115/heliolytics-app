// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/ai_settings.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_parts.dart';
import 'package:heliolytics/modules/ai_settings/views/ai_settings_copy.dart';

/// The models a service offers, with a search. Closes with the id of the one
/// that was picked.
class AiModelSheet extends StatefulWidget {
  const AiModelSheet({super.key, required this.models, required this.current});

  final List<AiModel> models;
  final String current;

  static Future<String?> open(
    BuildContext context, {
    required List<AiModel> models,
    required String current,
  }) => showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.td.bg,
    builder: (_) => AiModelSheet(models: models, current: current),
  );

  @override
  State<AiModelSheet> createState() => _AiModelSheetState();
}

class _AiModelSheetState extends State<AiModelSheet> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// The models that hold every typed word in their name or id.
  List<AiModel> get _matches {
    final words = _query.text.toLowerCase().split(RegExp(r'\s+'));
    return [
      for (final model in widget.models)
        if (words.every('${model.name} ${model.id}'.toLowerCase().contains))
          model,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final matches = _matches;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.85,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp16,
            TdSize.sp10,
            TdSize.sp16,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              const Center(child: TdGrabHandle()),
              const AiText.title(AiSettingsCopy.chooseModel),
              _search(context),
              Expanded(
                child: matches.isEmpty
                    ? const AiText.body(AiSettingsCopy.noModels)
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: TdSize.sp16),
                        itemCount: matches.length,
                        itemBuilder: (context, index) =>
                            _row(context, matches[index]),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _search(BuildContext context) {
    final colors = context.td;
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsBodyLg,
      fontWeight: TdWeight.fwSemibold,
      color: colors.ink,
    );
    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp14,
        vertical: TdSize.sp10,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rXl),
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Icon(TdIcons.search, size: 18, color: colors.mut),
          Expanded(
            child: TextField(
              controller: _query,
              autocorrect: false,
              onChanged: (_) => setState(() {}),
              cursorColor: colors.acx,
              style: style,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: AiSettingsCopy.searchModels,
                hintStyle: style.copyWith(
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                ),
              ),
            ),
          ),
          if (_query.text.isNotEmpty)
            TdTap(
              label: AiSettingsCopy.clearSearch,
              onTap: () => setState(_query.clear),
              child: Icon(TdIcons.x, size: 18, color: colors.ink),
            ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, AiModel model) {
    final picked = model.id == widget.current;
    return TdTap(
      selected: picked,
      onTap: () => Navigator.of(context).pop(model.id),
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp8),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.td.line)),
        ),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AiText.title(model.name),
                  if (model.name != model.id) AiText.body(model.id),
                ],
              ),
            ),
            if (picked) Icon(TdIcons.check, size: 18, color: context.td.acx),
          ],
        ),
      ),
    );
  }
}
