// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/zepp_sign_in/views/zepp_sign_in_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The entry row the Auth key page and the setup key gate share: a line of
/// text and the Sign in with Zepp pill. It opens the Zepp sign-in page and
/// passes the key that page returns, once, to [onKey]. The caller fills its
/// own key field and saves through its own path.
///
/// While [enabled] is false the pill is drawn disabled and does nothing.
class ZeppLinkRow extends StatefulWidget {
  const ZeppLinkRow({
    super.key,
    required this.enabled,
    required this.onKey,
    this.fetched = false,
  });

  /// The key of the pill that opens the sign-in page.
  static const Key pillKey = ValueKey('zepp-link-pill');

  /// Whether Zepp sign in exists in this build.
  final bool enabled;

  /// Receives the key the sign-in page returned.
  final ValueChanged<String> onKey;

  /// True once the caller's key came from Zepp: the line and the pill then
  /// read `Fetched from Zepp` and `Sign in again`.
  final bool fetched;

  @override
  State<ZeppLinkRow> createState() => _ZeppLinkRowState();
}

class _ZeppLinkRowState extends State<ZeppLinkRow> {
  bool _opening = false;

  /// Opens the sign-in page. A second tap while it is open does nothing.
  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    try {
      final key = await Get.toNamed<String>(Routes.zeppSignIn);
      if (key != null && mounted) widget.onKey(key);
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    // The pill moves under the line when both do not fit.
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: TdSize.sp10,
        runSpacing: TdSize.sp6,
        children: [
          Text(
            widget.fetched ? ZeppSignInCopy.fetched : ZeppSignInCopy.pasteOr,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
          TdPill(
            key: ZeppLinkRow.pillKey,
            label: widget.fetched
                ? ZeppSignInCopy.entryAgain
                : ZeppSignInCopy.entry,
            icon: TdIcons.keyRound,
            tone: widget.enabled ? PillTone.ink : PillTone.well,
            size: PillSize.action,
            labelColor: widget.enabled ? null : colors.dim,
            onTap: widget.enabled ? () => unawaited(_open()) : null,
          ),
        ],
      ),
    );
  }
}
