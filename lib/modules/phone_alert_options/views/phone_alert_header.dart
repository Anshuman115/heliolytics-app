// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/widgets/components/td_back_bar.dart';
import 'package:heliolytics/core/widgets/components/td_discard_scope.dart';
import 'package:heliolytics/core/widgets/components/td_icon_button.dart';

/// The back bar Phone alert options draws: back, the page title and the
/// section action, bell on Alert options and phone on Call buzz. A page with
/// no section action draws none.
class PhoneAlertHeader extends StatelessWidget {
  const PhoneAlertHeader({
    super.key,
    required this.title,
    this.actionIcon,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final IconData? actionIcon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return TdBackBar(
      title: title,
      onBack: () => TdDiscardScope.leave(context),
      actions: [
        if (onAction case final action?)
          TdIconButton(
            icon: actionIcon!,
            iconSize: 17,
            label: actionLabel,
            onPressed: action,
          ),
      ],
    );
  }
}
