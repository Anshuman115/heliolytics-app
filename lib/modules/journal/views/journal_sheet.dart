// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/error_messages.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/journal.dart';
import 'package:heliolytics/data/services/ai/journal_service.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/storage/journal_draft_storage.dart';
import 'package:heliolytics/modules/journal/controllers/journal_entry_controller.dart';
import 'package:heliolytics/modules/journal/views/journal_copy.dart';
import 'package:heliolytics/modules/journal/views/journal_parts.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Opens the journal sheet for [dayKey]. [known] is that day's stored note
/// when the caller has read it.
///
/// [linksToPage] draws the way to the Journal page, for a caller that is not
/// that page.
Future<void> openJournalSheet(
  BuildContext context, {
  required String dayKey,
  JournalDay? known,
  bool linksToPage = true,
}) async {
  final openPage = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // A drag would close the sheet without asking about unsaved text.
    enableDrag: false,
    backgroundColor: Colors.transparent,
    barrierColor: context.td.ink.withValues(alpha: 0.45),
    builder: (_) => JournalSheet(
      create: () => JournalEntryController(
        dayKey: dayKey,
        known: known,
        service: Get.find<JournalService>(),
        drafts: Get.find<JournalDraftStorage>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
      linksToPage: linksToPage,
    ),
  );
  if (openPage ?? false) unawaited(Get.toNamed<void>(Routes.journal));
}

/// One day's tags and text. It closes when the server has them; until then
/// everything typed stays in the fields.
class JournalSheet extends StatefulWidget {
  const JournalSheet({
    super.key,
    required this.create,
    this.linksToPage = true,
  });

  final JournalEntryController Function() create;
  final bool linksToPage;

  @override
  State<JournalSheet> createState() => _JournalSheetState();
}

class _JournalSheetState extends State<JournalSheet> {
  late final JournalEntryController _entry = widget.create();
  late final AppLifecycleListener _lifecycle;

  /// Keeps the fields' state when the scope around them changes.
  final GlobalKey _body = GlobalKey();
  final GlobalKey _noticeKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _entry.onStart();
    // The system may end a hidden app, and the typed text with it.
    _lifecycle = AppLifecycleListener(
      onHide: () => unawaited(_entry.keepDraft()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _entry.onDelete();
    super.dispose();
  }

  Future<void> _save() async {
    final saved = await _entry.save();
    if (!mounted) return;
    if (saved) return Navigator.of(context).pop();
    // The reason may sit under the fold of a small screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notice = _noticeKey.currentContext;
      if (notice != null) unawaited(Scrollable.ensureVisible(notice));
    });
  }

  Future<void> _openPage() async {
    if (!_entry.addTypedTag()) return;
    await _entry.keepDraft();
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final body = KeyedSubtree(key: _body, child: _sheet(context));
    return _entry.saving.value
        ? TdSheetScope(open: true, onClose: null, child: body)
        : TdDiscardScope(dirty: _entry.dirty, child: body);
  });

  Widget _sheet(BuildContext context) {
    final td = context.td;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: td.card,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(TdSize.rCard),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp20,
              TdSize.sp18,
              TdSize.sp20,
              TdSize.sp16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp12,
              children: [
                _head(context),
                Flexible(
                  child: SingleChildScrollView(
                    child: AbsorbPointer(
                      absorbing: _entry.saving.value,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: TdSize.sp12,
                        children: [
                          _fields(context),
                          if (_problem case final problem?)
                            _notice(context, problem),
                        ],
                      ),
                    ),
                  ),
                ),
                _button(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _head(BuildContext context) {
    final td = context.td;
    final saving = _entry.saving.value;
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp2,
            children: [
              Text(
                formatDayLabel(_entry.dayKey),
                style: journalSans(
                  size: TdSize.fsH3,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                  height: 28 / TdSize.fsH3,
                ),
              ),
              if (widget.linksToPage)
                TdTap(
                  onTap: saving ? null : _openPage,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        JournalCopy.allNotes,
                        style: journalSans(
                          size: TdSize.fsLabel,
                          weight: TdWeight.fwMedium,
                          color: td.acx,
                        ),
                      ),
                      Icon(TdIcons.chevronRight, size: 14, color: td.acx),
                    ],
                  ),
                ),
            ],
          ),
        ),
        TdIconButton(
          icon: TdIcons.x,
          kind: IconButtonKind.well,
          label: JournalCopy.close,
          onPressed: saving
              ? null
              : () => unawaited(TdDiscardScope.leave(context)),
        ),
      ],
    );
  }

  Widget _fields(BuildContext context) {
    final td = context.td;
    final chosen = _entry.tags;
    final offered = {...JournalRules.fixedTags, ..._entry.ownTags, ...chosen};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp12,
      children: [
        Wrap(
          spacing: TdSize.sp8,
          runSpacing: TdSize.sp8,
          children: [
            for (final tag in offered)
              JournalTagChip(
                label: JournalCopy.tag(tag),
                selected: chosen.contains(tag),
                onTap: _entry.atTagLimit && !chosen.contains(tag)
                    ? null
                    : () => _entry.toggle(tag),
              ),
          ],
        ),
        _field(
          context,
          child: Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(
                child: _input(
                  context,
                  controller: _entry.tagField,
                  hint: JournalCopy.ownTagHint,
                  onSubmitted: (_) => _entry.addTypedTag(),
                ),
              ),
              if (_entry.typedTag.value.trim().isNotEmpty)
                TdIconButton(
                  icon: TdIcons.plus,
                  kind: IconButtonKind.ink,
                  size: 28,
                  label: JournalCopy.addTag,
                  onPressed: _entry.addTypedTag,
                ),
            ],
          ),
        ),
        if (_entry.atTagLimit || _entry.tagRefused.value)
          Text(
            _entry.atTagLimit ? JournalCopy.tagLimit : JournalCopy.tagRule,
            style: journalSans(size: TdSize.fsSm, color: td.mut),
          ),
        _field(
          context,
          child: _input(
            context,
            controller: _entry.textField,
            hint: JournalCopy.textHint,
            minLines: 3,
            maxLines: 6,
          ),
        ),
        if (_entry.textLength > JournalRules.maxText - 50)
          Text(
            JournalCopy.textCount(_entry.textLength),
            textAlign: TextAlign.end,
            style: journalSans(
              size: TdSize.fsSm,
              color: _entry.textTooLong ? td.acx : td.mut,
              weight: _entry.textTooLong ? TdWeight.fwBold : TdWeight.fwRegular,
            ),
          ),
      ],
    );
  }

  Widget _field(BuildContext context, {required Widget child}) => Container(
    constraints: const BoxConstraints(minHeight: 48),
    alignment: Alignment.centerLeft,
    padding: const EdgeInsets.symmetric(
      horizontal: TdSize.sp14,
      vertical: TdSize.sp10,
    ),
    decoration: BoxDecoration(
      color: context.td.well,
      borderRadius: BorderRadius.circular(TdSize.rTile),
    ),
    child: child,
  );

  Widget _input(
    BuildContext context, {
    required TextEditingController controller,
    required String hint,
    int minLines = 1,
    int maxLines = 1,
    ValueChanged<String>? onSubmitted,
  }) {
    final td = context.td;
    final style = journalSans(size: TdSize.fsBodyLg, color: td.ink);
    return Material(
      type: MaterialType.transparency,
      child: TextField(
        controller: controller,
        readOnly: _entry.saving.value,
        minLines: minLines,
        maxLines: maxLines,
        textCapitalization: TextCapitalization.sentences,
        onSubmitted: onSubmitted,
        // Keeps the keyboard up, so tags can be typed one after another.
        onEditingComplete: onSubmitted == null ? null : () {},
        cursorColor: td.ink,
        style: style,
        decoration: InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          hintText: hint,
          hintMaxLines: 2,
          hintStyle: style.copyWith(color: td.mut),
        ),
      ),
    );
  }

  /// The one line under the fields: why the note is not saved.
  String? get _problem {
    if (_entry.joined.value) return JournalCopy.joined;
    if (_entry.savedOffline.value) return JournalCopy.offline;
    if (_entry.saveError.value case final error?) {
      return JournalCopy.saveFailed(friendlyError(error).message);
    }
    if (_entry.saving.value) return null;
    if (_entry.unsaved) return JournalCopy.unsavedNote;
    if (_entry.readFailed.value) return JournalCopy.readFailed;
    return null;
  }

  Widget _notice(BuildContext context, String problem) {
    final td = context.td;
    return Row(
      key: _noticeKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp8,
      children: [
        Icon(TdIcons.circleAlert, size: 16, color: td.acx),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp8,
            children: [
              Text(
                problem,
                style: journalSans(
                  size: TdSize.fsSm,
                  color: td.ink,
                  height: 1.35,
                ),
              ),
              if (_entry.unsaved && !_entry.saving.value)
                TdPill(
                  label: JournalCopy.discard,
                  tone: PillTone.well,
                  size: PillSize.compact,
                  onTap: () => unawaited(_entry.discardDraft()),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _button() => _entry.saving.value
      ? const TdButton(
          label: JournalCopy.saving,
          icon: TdIcons.loader,
          kind: ButtonKind.secondary,
        )
      : TdButton(
          label: JournalCopy.save,
          icon: TdIcons.check,
          onPressed: _entry.canSave ? () => unawaited(_save()) : null,
        );
}
