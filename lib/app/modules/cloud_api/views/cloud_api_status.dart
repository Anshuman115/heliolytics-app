// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/cloud_api/controllers/cloud_api_controller.dart';
import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_copy.dart';

/// The test status row: the dot, the word and the right-hand detail.
class CloudApiStatus extends StatelessWidget {
  const CloudApiStatus({super.key, required this.controller});

  final CloudApiController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final status = controller.testStatus.value;
    final latency = controller.latencyMs;
    final dot = switch (status) {
      CloudApiTestStatus.notTested => _Dot(fill: colors.dim),
      CloudApiTestStatus.testing => _Dot(ring: colors.acx),
      CloudApiTestStatus.connected => _Dot(fill: colors.ac),
      CloudApiTestStatus.failed => _Dot(fill: colors.acx),
    };
    final label = switch (status) {
      CloudApiTestStatus.notTested => CloudApiCopy.notTested,
      CloudApiTestStatus.testing => CloudApiCopy.contactingServer,
      CloudApiTestStatus.connected => CloudApiCopy.connected,
      CloudApiTestStatus.failed => CloudApiCopy.noAnswer,
    };
    final labelColor = switch (status) {
      CloudApiTestStatus.notTested || CloudApiTestStatus.testing => colors.mut,
      CloudApiTestStatus.connected || CloudApiTestStatus.failed => colors.acx,
    };
    final detail = switch (status) {
      CloudApiTestStatus.connected =>
        latency == null ? null : CloudApiCopy.latency(latency),
      CloudApiTestStatus.failed => CloudApiCopy.checkUrlAndKey,
      CloudApiTestStatus.notTested || CloudApiTestStatus.testing => null,
    };
    return SizedBox(
      height: 18,
      child: Row(
        spacing: TdSize.sp8,
        children: [
          dot,
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBody,
              fontWeight: TdWeight.fwBold,
              color: labelColor,
              height: 18 / TdSize.fsBody,
            ),
          ),
          if (detail != null)
            Expanded(
              child: Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The 8 px status dot, filled or as the contacting ring.
class _Dot extends StatelessWidget {
  const _Dot({this.fill, this.ring});

  final Color? fill;
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: ring == null
            ? null
            : Border.all(color: ring!, width: TdSize.sp1 + 0.5),
      ),
    );
  }
}
