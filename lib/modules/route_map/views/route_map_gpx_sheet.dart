// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/route_map/controllers/route_map_controller.dart';
import 'package:heliolytics/modules/route_map/views/route_map_copy.dart';

/// The GPX export sheet, drawn over the page with a scrim.
class RouteMapGpxSheet extends StatelessWidget {
  const RouteMapGpxSheet({super.key, required this.controller});

  final RouteMapController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    TextStyle text(double size, Color color, [FontWeight? weight]) => TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: size,
      fontWeight: weight ?? TdWeight.fwRegular,
      color: color,
    );
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTap: controller.closeExport,
            child: ColoredBox(color: colors.ink.withValues(alpha: 0.45)),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(TdSize.rCard),
                ),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  TdSize.sp22,
                  TdSize.sp16,
                  TdSize.sp22,
                  TdSize.sp18,
                ),
                child: Obx(() {
                  final file = controller.gpxFile.value;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: TdSize.sp12,
                    children: [
                      const Center(child: TdGrabHandle()),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              RouteMapCopy.sheetCaption,
                              style: text(
                                TdSize.fsCaption,
                                colors.mut,
                                TdWeight.fwMedium,
                              ).copyWith(letterSpacing: TdSize.lsCaps),
                            ),
                          ),
                          TdIconButton(
                            icon: TdIcons.x,
                            label: RouteMapCopy.close,
                            onPressed: controller.closeExport,
                          ),
                        ],
                      ),
                      Text(
                        RouteMapCopy.sheetTitle,
                        style: text(TdSize.fsH2, colors.ink, TdWeight.fwBold),
                      ),
                      Container(
                        padding: const EdgeInsets.all(TdSize.sp12),
                        decoration: BoxDecoration(
                          color: colors.well,
                          borderRadius: BorderRadius.circular(TdSize.rXl),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: TdSize.sp2,
                          children: [
                            Text(
                              controller.fileName,
                              style: text(
                                TdSize.fsBodyLg,
                                colors.ink,
                                TdWeight.fwBold,
                              ),
                            ),
                            Text(
                              file == null
                                  ? RouteMapCopy.preparing
                                  : RouteMapCopy.fileSize(
                                      file.bytes,
                                      controller.distanceText,
                                    ),
                              style: text(TdSize.fsCaption, colors.mut),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        RouteMapCopy.sheetNote,
                        style: text(TdSize.fsCaption, colors.mut),
                      ),
                      TdButton(
                        label: RouteMapCopy.share,
                        icon: TdIcons.share2,
                        onPressed: file == null
                            ? null
                            : () => unawaited(controller.share()),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
