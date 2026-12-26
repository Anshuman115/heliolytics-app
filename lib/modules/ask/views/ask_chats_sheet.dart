// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/ai_chat.dart';
import 'package:heliolytics/modules/ask/controllers/ask_controller.dart';
import 'package:heliolytics/modules/ask/views/ask_answer.dart';
import 'package:heliolytics/modules/ask/views/ask_copy.dart';

/// Shows the past chats over the page and reads them again.
Future<void> showAskChats(BuildContext context, AskController controller) {
  unawaited(controller.loadChats());
  final colors = context.td;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: colors.card,
    barrierColor: colors.ink.withValues(alpha: 0.45),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(TdSize.rCard)),
    ),
    builder: (_) => _ChatsSheet(controller: controller),
  );
}

class _ChatsSheet extends StatelessWidget {
  const _ChatsSheet({required this.controller});

  final AskController controller;

  Future<void> _confirm(
    BuildContext context, {
    required String title,
    required String body,
    required Future<bool> Function() delete,
  }) => showDialog<void>(
    context: context,
    barrierColor: context.td.ink.withValues(alpha: 0.45),
    builder: (_) => _DeleteDialog(title: title, body: body, delete: delete),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp20,
            TdSize.sp10,
            TdSize.sp20,
            TdSize.sp16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 4, child: Center(child: TdGrabHandle())),
              const SizedBox(height: TdSize.sp12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      AskCopy.pastChats,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsTitle,
                        fontWeight: TdWeight.fwBold,
                        letterSpacing: -0.2,
                        color: colors.ink,
                      ),
                    ),
                  ),
                  TdIconButton(
                    icon: TdIcons.x,
                    kind: IconButtonKind.well,
                    size: 32,
                    label: AskCopy.close,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: TdSize.sp8),
              Flexible(child: Obx(() => _list(context))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list(BuildContext context) {
    final chats = controller.chats.value;
    if (controller.chatsFailure.value != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: TdSize.sp12),
        child: AskNotice(
          text: AskCopy.chatsNotLoaded,
          action: AskCopy.tryAgain,
          onAction: controller.loadChats,
        ),
      );
    }
    if (chats == null) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp10,
        children: [
          SizedBox(height: TdSize.sp2),
          TdSkeleton(height: 40, radius: TdSize.rLg),
          TdSkeleton(height: 40, radius: TdSize.rLg),
          TdSkeleton(height: 40, radius: TdSize.rLg),
        ],
      );
    }
    if (chats.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: TdSize.sp12),
        child: AskNotice(text: AskCopy.noChats),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: chats.length,
            separatorBuilder: (context, _) => SizedBox(
              height: TdSize.rHair,
              child: ColoredBox(color: context.td.line),
            ),
            itemBuilder: (context, index) => _ChatRow(
              chat: chats[index],
              open: chats[index].id == controller.chatId.value,
              onOpen: () {
                Navigator.of(context).pop();
                unawaited(controller.openChat(chats[index].id));
              },
              onDelete: () => _confirm(
                context,
                title: AskCopy.deleteOneTitle,
                body: AskCopy.deleteBody,
                delete: () => controller.deleteChat(chats[index].id),
              ),
            ),
          ),
        ),
        const SizedBox(height: TdSize.sp12),
        TdButton(
          label: AskCopy.deleteAll,
          kind: ButtonKind.secondary,
          height: 44,
          radius: TdSize.rXl,
          onPressed: () => _confirm(
            context,
            title: AskCopy.deleteAllTitle,
            body: AskCopy.deleteAllBody,
            delete: controller.deleteAllChats,
          ),
        ),
      ],
    );
  }
}

class _ChatRow extends StatelessWidget {
  const _ChatRow({
    required this.chat,
    required this.open,
    required this.onOpen,
    required this.onDelete,
  });

  final AiChatSummary chat;
  final bool open;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      children: [
        Expanded(
          child: TdTap(
            selected: open,
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: TdSize.sp10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp2,
                children: [
                  Text(
                    chat.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: open ? TdWeight.fwBold : TdWeight.fwMedium,
                      height: 18 / TdSize.fsBody,
                      color: colors.ink,
                    ),
                  ),
                  Text(
                    formatDayLabel(dayKeyFor(istWallClock(chat.updatedAt))),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      height: 14 / TdSize.fsCaption,
                      color: colors.mut,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Semantics(
          container: true,
          child: TdTap(
            label: AskCopy.deleteOne(chat.title),
            onTap: onDelete,
            child: SizedBox.square(
              dimension: TdTap.minSize,
              child: Icon(TdIcons.trash2, size: 17, color: colors.mut),
            ),
          ),
        ),
      ],
    );
  }
}

/// Asks before a delete, and stays with a line when the server did not do it.
class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog({
    required this.title,
    required this.body,
    required this.delete,
  });

  final String title;
  final String body;
  final Future<bool> Function() delete;

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  static const double _width = 300;
  static const double _buttonHeight = 44;

  bool _deleting = false;
  bool _failed = false;

  Future<void> _delete() async {
    setState(() {
      _deleting = true;
      _failed = false;
    });
    final deleted = await widget.delete();
    if (!mounted) return;
    if (deleted) return Navigator.of(context).pop();
    setState(() {
      _deleting = false;
      _failed = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    TextStyle line(Color color) => TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsLabel,
      height: 17 / TdSize.fsLabel,
      color: color,
    );
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          width: _width,
          padding: const EdgeInsets.all(TdSize.sp20),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(TdSize.r24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              Text(
                widget.title,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsValue,
                  fontWeight: TdWeight.fwBold,
                  letterSpacing: -0.4,
                  color: colors.ink,
                ),
              ),
              Text(widget.body, style: line(colors.mut)),
              if (_failed) Text(AskCopy.notDeleted, style: line(colors.acx)),
              const SizedBox(height: TdSize.sp2),
              Row(
                spacing: TdSize.sp8,
                children: [
                  Expanded(
                    child: TdButton(
                      label: _deleting ? AskCopy.deleting : AskCopy.delete,
                      kind: ButtonKind.secondary,
                      height: _buttonHeight,
                      radius: TdSize.rXl,
                      onPressed: _deleting ? null : _delete,
                    ),
                  ),
                  Expanded(
                    child: TdButton(
                      label: AskCopy.keep,
                      height: _buttonHeight,
                      radius: TdSize.rXl,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
