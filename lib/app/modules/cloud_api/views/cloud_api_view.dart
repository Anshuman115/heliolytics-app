// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/cloud_api/controllers/cloud_api_controller.dart';
import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_actions.dart';
import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_copy.dart';
import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_fields.dart';
import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_header.dart';
import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_hero.dart';
import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_skeleton.dart';
import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_status.dart';

/// You & settings › Cloud API: the stored origin and phone key, a test probe
/// of the typed values and the save.
class CloudApiView extends GetView<CloudApiController> {
  const CloudApiView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return ClipRRect(
      borderRadius: BorderRadius.circular(TdSize.rScreen),
      child: Material(
        color: colors.bg,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp16,
            TdSize.sp18,
            TdSize.sp16,
            TdSize.sp16,
          ),
          child: Obx(() {
            final state = controller.state;
            final toast =
                controller.saveStatus.value == CloudApiSaveStatus.saved ||
                controller.saveStatus.value == CloudApiSaveStatus.failed;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                const CloudApiHeader(),
                CloudApiHero(state: state),
                if (state == CloudApiPageState.loading)
                  const CloudApiSkeleton()
                else if (state == CloudApiPageState.loadFailed) ...[
                  Text(
                    CloudApiCopy.loadFailed,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBodyLg,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                      height: 19 / TdSize.fsBodyLg,
                    ),
                  ),
                  const TdHandNote(CloudApiCopy.noteCheckConnection),
                ] else ...[
                  const TdHandNote(CloudApiCopy.noteOwnServer),
                  CloudApiUrlField(controller: controller),
                  CloudApiKeyField(controller: controller),
                  CloudApiStatus(controller: controller),
                ],
                const Spacer(),
                CloudApiActions(controller: controller, state: state),
                if (toast) CloudApiToast(controller: controller),
              ],
            );
          }),
        ),
      ),
    );
  }
}
