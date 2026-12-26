// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/today_layout.dart';
import 'package:heliolytics/modules/edit_today/bindings/edit_today_binding.dart';
import 'package:heliolytics/modules/edit_today/controllers/edit_today_controller.dart';
import 'package:heliolytics/modules/edit_today/views/edit_today_copy.dart';
import 'package:heliolytics/modules/today/views/today_overlays.dart';
import 'package:heliolytics/modules/today/views/today_parts.dart';
import 'package:heliolytics/modules/today/views/today_view.dart';

/// Today › Edit Today: the Today page behind the edit sheet, its states and
/// the hold menu.
class EditTodayView extends GetView<EditTodayController> {
  const EditTodayView({super.key, this.todayTag, this.onClose});

  /// The Today controller tag this page drew behind the sheet.
  final String? todayTag;

  /// Closes the route after Cancel and after a saved Done.
  final VoidCallback? onClose;

  /// Done and Retry: a saved layout returns to the Today page this was opened
  /// from; a failed save stays on the sheet.
  Future<void> _save(Future<bool> Function() write) async {
    final editor = controller;
    if (await write() && !editor.isClosed) onClose?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      // The route has no Scaffold above it: the Material gives the page's text
      // the theme's style instead of the debug underline.
      return TdSheetScope(
        open: state == EditTodayPageState.longPressMenu,
        onClose: controller.closeMenu,
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            fit: StackFit.expand,
            children: [
              TodayView(
                tag: todayTag ?? EditTodayBinding.todayTag,
                editing: true,
                footer: _footer(context, state),
                onShowCards: controller.showCards,
                onEdit: controller.startEdit,
              ),
              _modal(context, state),
              if (state == EditTodayPageState.savedToast)
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: TdSize.sp64 + TdSize.sp16,
                  child: Center(
                    child: TdToast(
                      icon: TdIcons.check,
                      label: EditTodayCopy.todaySaved,
                      size: TdToastSize.compact,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  Widget? _footer(BuildContext context, EditTodayPageState state) {
    if (controller.sheetOpen.value) return null;
    if (state == EditTodayPageState.allHidden) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: TdSize.sp10),
          const TdHandNote(
            EditTodayCopy.justTheNumber,
            size: TdHandNoteSize.compact,
          ),
          const SizedBox(height: TdSize.sp64 + TdSize.sp40 + TdSize.sp6),
          _editRow(context),
        ],
      );
    }
    if (state == EditTodayPageState.savedToast) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: TdSize.sp22),
          _editRow(context),
        ],
      );
    }
    return null;
  }

  Widget _editRow(BuildContext context) => Align(
    alignment: Alignment.center,
    child: TdTap(
      onTap: controller.startEdit,
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp8,
          horizontal: TdSize.sp16,
        ),
        decoration: BoxDecoration(
          color: context.td.card,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp6,
          children: [
            Icon(TdIcons.pencil, size: 14, color: context.td.ink),
            Text(
              EditTodayCopy.edit,
              style: _sans(TdSize.fsLabel, TdWeight.fwBold, context.td.ink),
            ),
          ],
        ),
      ),
    ),
  );

  /// The hold menu, or the edit sheet it hides. Only Cancel and Done leave the
  /// sheet, so a tap on its scrim keeps the edit.
  Widget _modal(BuildContext context, EditTodayPageState state) {
    final card = state == EditTodayPageState.longPressMenu
        ? controller.menuCard.value
        : null;
    return TdModalLayer(
      label: card == null
          ? EditTodayCopy.sheetTitle
          : EditTodayCopy.cardLabel(card),
      onDismiss: card == null ? null : controller.closeMenu,
      alignment: card == null ? Alignment.bottomCenter : Alignment.topLeft,
      scrim: todayScrim(context),
      child: card != null
          ? _holdMenu(context)
          : controller.sheetOpen.value
          ? _sheet(context, state)
          : null,
    );
  }

  Widget _sheet(BuildContext context, EditTodayPageState state) {
    final top = state == EditTodayPageState.saveFailed
        ? TdSize.sp64 * 2 + TdSize.sp22
        : TdSize.sp64 * 2 + TdSize.sp40 + TdSize.sp2;
    return SizedBox(
      key: const ValueKey('sheet'),
      height: MediaQuery.sizeOf(context).height - top,
      child: TdCard(
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp18,
          TdSize.sp10,
          TdSize.sp18,
          TdSize.sp16,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp8,
            children: [
              const Center(child: TdGrabHandle()),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: TdSize.sp32 - TdSize.sp2,
                ),
                child: _sheetHead(context, state),
              ),
              Expanded(
                child: Opacity(
                  opacity: state == EditTodayPageState.saving ? 0.4 : 1,
                  child: IgnorePointer(
                    ignoring: state == EditTodayPageState.saving,
                    child: _sheetBody(context, state),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sheetBody(BuildContext context, EditTodayPageState state) {
    final td = context.td;
    // Enlarged text leaves the rest list no room of its own, so the whole
    // sheet scrolls instead of the list alone.
    final large = tdLargeText(context);
    final rest = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        for (final id in controller.restCards) _restRow(context, id),
        if (state == EditTodayPageState.thirdPinRefused) ...[
          const Center(
            child: TdToast(
              icon: TdIcons.pin,
              label: EditTodayCopy.twoPinned,
              size: TdToastSize.compact,
            ),
          ),
        ],
        if (state == EditTodayPageState.saveFailed) ...[
          const SizedBox(height: TdSize.sp8),
          TdBanner(
            icon: TdIcons.cloudOff,
            title: EditTodayCopy.couldNotSave,
            subtitle: EditTodayCopy.keptOnThisPhone,
            actionLabel: EditTodayCopy.retry,
            onAction: () => _save(controller.retry),
            size: TdBannerSize.problem,
            radius: TdSize.r22,
          ),
        ],
      ],
    );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Text(
          EditTodayCopy.subtitle,
          style: _sans(TdSize.fsSm, TdWeight.fwRegular, td.mut),
        ),
        const TodayCaption(EditTodayCopy.topCard),
        _recoveryRow(context),
        _pinnedHead(context),
        _pinnedRows(context),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: TdSize.sp13),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TodayCaption(EditTodayCopy.rest, color: td.mut),
              Text(
                EditTodayCopy.pinShow,
                style: _sans(TdSize.fsXs, TdWeight.fwBold, td.mut),
              ),
            ],
          ),
        ),
        if (large)
          rest
        else
          Expanded(child: SingleChildScrollView(child: rest)),
      ],
    );
    return large ? SingleChildScrollView(child: body) : body;
  }

  Widget _sheetHead(BuildContext context, EditTodayPageState state) {
    final td = context.td;
    final saving = state == EditTodayPageState.saving;
    return Row(
      children: [
        Expanded(
          child: Text(
            EditTodayCopy.sheetTitle,
            style: _sans(TdSize.fsTitle, TdWeight.fwBold, td.ink),
          ),
        ),
        TdTap(
          onTap: () {
            controller.cancel();
            onClose?.call();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: TdSize.sp10),
            child: Text(
              EditTodayCopy.cancel,
              style: _sans(TdSize.fsLabel, TdWeight.fwRegular, td.mut),
            ),
          ),
        ),
        if (saving)
          const TdPill(
            label: EditTodayCopy.saving,
            icon: TdIcons.loader,
            tone: PillTone.ink,
            size: PillSize.action,
          )
        else
          TdPill(
            label: EditTodayCopy.done,
            tone: PillTone.ink,
            size: PillSize.action,
            onTap: () => _save(controller.done),
          ),
      ],
    );
  }

  Widget _recoveryRow(BuildContext context) {
    final td = context.td;
    return Container(
      constraints: const BoxConstraints(minHeight: TdSize.sp40 + TdSize.sp4),
      padding: const EdgeInsets.only(left: TdSize.sp10, right: TdSize.sp6),
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rXl),
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Icon(TdIcons.lock, size: 16, color: td.dim),
          Icon(TdIcons.sun, size: 18, color: td.acx),
          Expanded(
            child: Text(
              EditTodayCopy.recovery,
              style: _sans(TdSize.fsBodyLg, TdWeight.fwBold, td.ink),
            ),
          ),
          _sheetChip(context, label: EditTodayCopy.alwaysFirst, color: td.mut),
        ],
      ),
    );
  }

  Widget _pinnedHead(BuildContext context) {
    final td = context.td;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: TdSize.sp13),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TodayCaption(EditTodayCopy.pinned, color: td.mut),
          Text(
            EditTodayCopy.pinnedCount(controller.pinnedCards.length),
            style: _sans(TdSize.fsXs, TdWeight.fwBold, td.mut),
          ),
        ],
      ),
    );
  }

  Widget _pinnedRows(BuildContext context) {
    final td = context.td;
    final pinned = controller.pinnedCards;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        if (pinned.isNotEmpty)
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: pinned.length,
            onReorder: controller.movePinned,
            itemBuilder: (context, index) {
              final id = pinned[index];
              return Padding(
                key: ValueKey(id),
                padding: EdgeInsets.only(
                  bottom: index == pinned.length - 1 ? 0 : TdSize.sp6,
                ),
                child: _pinnedRow(context, id, index, td),
              );
            },
          ),
        if (controller.emptySlots > 0) _emptySlot(td),
      ],
    );
  }

  void _openMenu(BuildContext context, TodayCardId id) {
    unawaited(Feedback.forLongPress(context));
    controller.openMenu(id);
  }

  Widget _pinnedRow(
    BuildContext context,
    TodayCardId id,
    int index,
    TdColors td,
  ) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onLongPress: () => _openMenu(context, id),
    child: Container(
      constraints: const BoxConstraints(minHeight: TdSize.sp40 + TdSize.sp4),
      padding: const EdgeInsets.only(right: TdSize.sp10),
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rXl),
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          ReorderableDragStartListener(
            index: index,
            // The whole left end of the row drags, not only the small grip.
            child: Container(
              color: Colors.transparent,
              height: TdSize.sp40 + TdSize.sp4,
              padding: const EdgeInsets.only(left: TdSize.sp10),
              child: Icon(TdIcons.gripVertical, size: 18, color: td.mut),
            ),
          ),
          Icon(_cardIcon(id), size: 18, color: td.acx),
          Expanded(
            child: Text(
              EditTodayCopy.cardLabel(id),
              style: _sans(TdSize.fsBodyLg, TdWeight.fwBold, td.ink),
            ),
          ),
          TdPill(
            label: EditTodayCopy.pinnedChip,
            icon: TdIcons.pin,
            tone: PillTone.accent,
            size: PillSize.regular,
            onTap: () => controller.unpin(id),
          ),
        ],
      ),
    ),
  );

  Widget _emptySlot(TdColors td) => TdDashed(
    color: td.line,
    radius: TdSize.rXl,
    child: SizedBox(
      height: TdSize.sp40 + TdSize.sp4,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp10),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            Icon(TdIcons.pin, size: 16, color: td.dim),
            Text(
              EditTodayCopy.pinCardHere,
              style: _sans(TdSize.fsLabel, TdWeight.fwRegular, td.mut),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _restRow(BuildContext context, TodayCardId id) {
    final td = context.td;
    final pinned = controller.isPinned(id);
    final full = controller.isFull(id);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () => _openMenu(context, id),
      child: Container(
        constraints: const BoxConstraints(minHeight: TdSize.sp40 + TdSize.sp4),
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp10),
        decoration: BoxDecoration(
          color: td.well,
          borderRadius: BorderRadius.circular(TdSize.rXl),
        ),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            // Only pinned rows drag, so a rest row draws no grip.
            const SizedBox(width: 18),
            Icon(_cardIcon(id), size: 18, color: td.acx),
            Expanded(
              child: Text(
                EditTodayCopy.cardLabel(id),
                style: _sans(TdSize.fsBodyLg, TdWeight.fwBold, td.ink),
              ),
            ),
            if (pinned)
              TdPill(
                label: EditTodayCopy.pinnedChip,
                icon: TdIcons.pin,
                tone: PillTone.accent,
                size: PillSize.regular,
                onTap: () => controller.unpin(id),
              )
            else if (full)
              Text(
                EditTodayCopy.full,
                style: _sans(TdSize.fsSm, TdWeight.fwBold, td.mut),
              )
            else
              _sheetChip(
                context,
                label: EditTodayCopy.pin,
                icon: TdIcons.pin,
                color: td.ink,
                onTap: () => controller.pin(id),
              ),
            TdToggle(
              offTrack: td.dl,
              label: EditTodayCopy.cardLabel(id),
              value: !controller.isHidden(id),
              onChanged: (shown) => controller.setHidden(id, hidden: !shown),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sheetChip(
    BuildContext context, {
    required String label,
    IconData? icon,
    required Color color,
    VoidCallback? onTap,
  }) => TdTap(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp6,
        horizontal: TdSize.sp10,
      ),
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp4,
        children: [
          if (icon != null) Icon(icon, size: 12, color: color),
          Text(label, style: _sans(TdSize.fsSm, TdWeight.fwBold, color)),
        ],
      ),
    ),
  );

  Widget _holdMenu(BuildContext context) {
    final td = context.td;
    return Padding(
      key: const ValueKey('menu'),
      padding: EdgeInsets.only(
        left: TdSize.sp16,
        // The layer starts below the status bar; the place is the screen's.
        top:
            TdSize.sp64 * 6 +
            TdSize.sp32 +
            TdSize.sp2 -
            MediaQuery.paddingOf(context).top,
      ),
      child: Container(
        width: TdSize.sp64 * 3 + TdSize.sp40 + TdSize.sp4,
        padding: const EdgeInsets.all(TdSize.sp6),
        decoration: BoxDecoration(
          color: td.card,
          borderRadius: BorderRadius.circular(TdSize.r22),
        ),
        child: SingleChildScrollView(
          child: Column(
            spacing: TdSize.sp6,
            children: [
              _menuItem(
                context,
                icon: TdIcons.pin,
                label: EditTodayCopy.menuPin,
                onTap: controller.menuPin,
              ),
              _menuItem(
                context,
                icon: TdIcons.eyeOff,
                label: EditTodayCopy.menuHide,
                onTap: controller.menuHide,
              ),
              _menuItem(
                context,
                icon: TdIcons.pencil,
                label: EditTodayCopy.menuEdit,
                onTap: controller.menuEdit,
                fill: td.well,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? fill,
  }) {
    final td = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: TdSize.sp40 + TdSize.sp4),
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp12),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(TdSize.rXl),
        ),
        child: Row(
          spacing: TdSize.sp12,
          children: [
            Icon(icon, size: 18, color: td.acx),
            Expanded(
              child: Text(
                label,
                style: _sans(TdSize.fsBodyLg, TdWeight.fwSemibold, td.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

IconData _cardIcon(TodayCardId id) => switch (id) {
  TodayCardId.sleep => TdIcons.moon,
  TodayCardId.load => TdIcons.trendingUp,
  TodayCardId.body => TdIcons.heartPulse,
  TodayCardId.day => TdIcons.footprints,
  TodayCardId.stress => TdIcons.activity,
};

TextStyle _sans(double size, FontWeight weight, Color color) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
);
