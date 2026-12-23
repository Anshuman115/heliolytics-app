// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/widgets/components/td_back_bar.dart';
import 'package:heliolytics/core/widgets/components/td_icon_button.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/modules/strap/views/strap_copy.dart';

/// The Strap page's back bar: back, the title and the Bluetooth action.
class StrapHeader extends StatelessWidget {
  const StrapHeader({super.key, this.title = StrapCopy.title});

  /// The page title; Sync details shares this bar.
  final String title;

  @override
  Widget build(BuildContext context) {
    return TdBackBar(
      title: title,
      actions: [
        TdIconButton(
          icon: TdIcons.bluetooth,
          label: StrapCopy.connectStrap,
          onPressed: () => Get.toNamed<void>(SetupWizard.first),
        ),
      ],
    );
  }
}
