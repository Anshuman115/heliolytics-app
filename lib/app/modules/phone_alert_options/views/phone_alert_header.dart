// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/widgets/components/td_back_bar.dart';
import 'package:heliolytics/app/core/widgets/components/td_icon_button.dart';

/// The back bar Phone alert options draws: back, the page title and the
/// section action, bell on Alert options and phone on Call buzz.
class PhoneAlertHeader extends StatelessWidget {
  const PhoneAlertHeader({
    super.key,
    required this.title,
    required this.actionIcon,
    this.onAction,
  });

  final String title;
  final IconData actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return TdBackBar(
      title: title,
      actions: [
        TdIconButton(icon: actionIcon, iconSize: 17, onPressed: onAction),
      ],
    );
  }
}
