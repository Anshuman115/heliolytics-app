// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/zepp_sign_in.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/controllers/zepp_sign_in_controller.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_sign_in_copy.dart';

/// The back bar: the close button and the page title.
class ZeppCloseBar extends StatelessWidget {
  const ZeppCloseBar({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp2,
        TdSize.sp4,
        TdSize.sp2,
        TdSize.sp2,
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          TdIconButton(icon: TdIcons.x, onPressed: onClose),
          Expanded(
            child: Text(
              ZeppSignInCopy.title,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: context.td.ink,
                height: 22 / TdSize.fsTitle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The big word and the chip under it.
class ZeppHero extends StatelessWidget {
  const ZeppHero({super.key, required this.state, required this.deviceName});

  final ZeppSignInPageState state;

  /// The found strap's name, the chip of the found frame.
  final String? deviceName;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final (word, chip) = switch (state) {
      ZeppSignInPageState.form => (
        ZeppSignInCopy.heroForm,
        const TdPill(label: ZeppSignInCopy.chipForm, icon: TdIcons.keyRound),
      ),
      ZeppSignInPageState.signingIn => (
        ZeppSignInCopy.heroForm,
        const TdPill(label: ZeppSignInCopy.chipSigningIn, icon: TdIcons.loader),
      ),
      ZeppSignInPageState.found => (
        ZeppSignInCopy.heroFound,
        TdPill(label: deviceName ?? '', icon: TdIcons.check),
      ),
      ZeppSignInPageState.wrongPassword => (
        ZeppSignInCopy.heroForm,
        const TdPill(
          label: ZeppSignInCopy.chipWrongPassword,
          icon: TdIcons.lock,
        ),
      ),
      ZeppSignInPageState.noConnection => (
        ZeppSignInCopy.heroForm,
        const TdPill(label: ZeppSignInCopy.chipOffline, icon: TdIcons.wifiOff),
      ),
      ZeppSignInPageState.noStrap => (
        ZeppSignInCopy.heroNoStrap,
        TdPill(
          label: ZeppSignInCopy.chipNoStrap,
          icon: TdIcons.watch,
          tone: PillTone.well,
          labelColor: colors.mut,
        ),
      ),
      ZeppSignInPageState.noKey => (
        ZeppSignInCopy.heroNoKey,
        const TdPill(
          label: ZeppSignInCopy.chipNoKey,
          icon: TdIcons.triangleAlert,
        ),
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp8,
      children: [
        Text(
          word,
          maxLines: 1,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsDisplaySm,
            fontWeight: TdWeight.fwBold,
            letterSpacing: -2.5,
            height: 1,
            color: state == ZeppSignInPageState.noStrap
                ? colors.dim
                : colors.ink,
          ),
        ),
        Align(alignment: Alignment.centerLeft, child: chip),
      ],
    );
  }
}

/// The email and password card with the line under it.
class ZeppFormCard extends StatelessWidget {
  const ZeppFormCard({
    super.key,
    required this.email,
    required this.password,
    required this.enabled,
    required this.wrongPassword,
    required this.obscured,
    required this.onToggleObscured,
    required this.onEmailChanged,
    required this.onPasswordChanged,
    required this.onSubmit,
  });

  /// The keys of the two text fields.
  static const Key emailKey = ValueKey('zepp-email');
  static const Key passwordKey = ValueKey('zepp-password');
  static const Key eyeKey = ValueKey('zepp-password-eye');

  final TextEditingController email;
  final TextEditingController password;

  /// False while a sign-in runs: OpenPencil draws both fields at half strength.
  final bool enabled;

  /// True in the wrong password frame: the password field takes the error
  /// outline and the line under it.
  final bool wrongPassword;

  final bool obscured;
  final VoidCallback onToggleObscured;
  final ValueChanged<String> onEmailChanged;
  final ValueChanged<String> onPasswordChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final caption = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsCaption,
      fontWeight: TdWeight.fwMedium,
      letterSpacing: TdSize.lsCaps,
      color: colors.mut,
      height: 14 / TdSize.fsCaption,
    );
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Text(ZeppSignInCopy.emailCaption, style: caption),
          _Field(
            icon: TdIcons.mail,
            enabled: enabled,
            child: TextField(
              key: emailKey,
              controller: email,
              enabled: enabled,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              enableSuggestions: false,
              cursorColor: colors.ink,
              onChanged: onEmailChanged,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBodyLg,
                fontWeight: TdWeight.fwMedium,
                color: colors.ink,
                height: 19 / TdSize.fsBodyLg,
              ),
              decoration: const InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: TdSize.sp4),
          Text(ZeppSignInCopy.passwordCaption, style: caption),
          _Field(
            icon: TdIcons.lock,
            enabled: enabled,
            error: wrongPassword,
            trailing: GestureDetector(
              key: eyeKey,
              behavior: HitTestBehavior.opaque,
              onTap: onToggleObscured,
              child: Icon(
                obscured ? TdIcons.eye : TdIcons.eyeOff,
                size: 18,
                color: colors.mut,
              ),
            ),
            child: TextField(
              key: passwordKey,
              controller: password,
              enabled: enabled,
              obscureText: obscured,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              enableSuggestions: false,
              cursorColor: colors.ink,
              onChanged: onPasswordChanged,
              onSubmitted: (_) => onSubmit(),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwMedium,
                letterSpacing: 2,
                color: colors.ink,
                height: 22 / TdSize.fsTitle,
              ),
              decoration: const InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
              ),
            ),
          ),
          if (wrongPassword)
            Row(
              spacing: TdSize.sp6,
              children: [
                Icon(TdIcons.triangleAlert, size: 14, color: colors.acx),
                Expanded(
                  child: Text(
                    ZeppSignInCopy.wrongPassword,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwBold,
                      color: colors.acx,
                      height: 15 / TdSize.fsSm,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// OpenPencil's 48 px well field: an icon, the input and an optional trailing action.
class _Field extends StatelessWidget {
  const _Field({
    required this.icon,
    required this.enabled,
    required this.child,
    this.error = false,
    this.trailing,
  });

  final IconData icon;
  final bool enabled;
  final bool error;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp14),
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rXl),
          border: error ? Border.all(color: colors.acx, width: 1.5) : null,
        ),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            Icon(icon, size: 18, color: error ? colors.acx : colors.mut),
            Expanded(child: child),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// The line under the form card: what sign-in the page takes.
class ZeppInfoLine extends StatelessWidget {
  const ZeppInfoLine({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp6),
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.info, size: 15, color: colors.mut),
          Expanded(
            child: Text(
              ZeppSignInCopy.emailOnly,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 15 / TdSize.fsSm,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The strap found on the account: its address and its auth key.
class ZeppDetailsCard extends StatelessWidget {
  const ZeppDetailsCard({
    super.key,
    required this.device,
    required this.keyText,
    required this.revealed,
    required this.onToggleKey,
  });

  /// The key of the eye that shows or hides the key.
  static const Key eyeKey = ValueKey('zepp-key-eye');

  final ZeppDevice device;

  /// The key as the row draws it: masked or whole. Null when the account
  /// holds no usable key.
  final String? keyText;

  /// True while [keyText] is the whole key, so the eye offers to hide it.
  final bool revealed;

  final VoidCallback onToggleKey;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final value = keyText;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp6,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        children: [
          _Row(
            label: ZeppSignInCopy.address,
            value: _valueText(colors, device.mac),
          ),
          _Row(
            label: ZeppSignInCopy.authKey,
            divided: true,
            value: value == null
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: TdSize.sp6,
                    children: [
                      Icon(TdIcons.triangleAlert, size: 14, color: colors.acx),
                      _valueText(
                        colors,
                        ZeppSignInCopy.notOnAccount,
                        color: colors.acx,
                      ),
                    ],
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: TdSize.sp6,
                    children: [
                      Flexible(
                        child: _valueText(colors, value, letterSpacing: 1),
                      ),
                      GestureDetector(
                        key: eyeKey,
                        behavior: HitTestBehavior.opaque,
                        onTap: onToggleKey,
                        child: Icon(
                          revealed ? TdIcons.eyeOff : TdIcons.eye,
                          size: 15,
                          color: colors.mut,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _valueText(
    TdColors colors,
    String text, {
    Color? color,
    double? letterSpacing,
  }) => Text(
    text,
    textAlign: TextAlign.end,
    style: TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsLabel,
      fontWeight: TdWeight.fwBold,
      letterSpacing: letterSpacing,
      color: color ?? colors.ink,
      height: 17 / TdSize.fsLabel,
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.divided = false});

  final String label;
  final Widget value;
  final bool divided;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      constraints: const BoxConstraints(minHeight: 39),
      padding: const EdgeInsets.symmetric(vertical: TdSize.sp11),
      decoration: BoxDecoration(
        border: divided ? Border(top: BorderSide(color: colors.line)) : null,
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
          Expanded(
            child: Align(alignment: Alignment.centerRight, child: value),
          ),
        ],
      ),
    );
  }
}

/// The empty card the no strap frame draws: five hollow dots and a line.
class ZeppNoStrapCard extends StatelessWidget {
  const ZeppNoStrapCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        spacing: TdSize.sp10,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: TdSize.sp8,
            children: [
              for (var i = 0; i < 5; i++) const TdDot(kind: DotKind.empty),
            ],
          ),
          Text(
            ZeppSignInCopy.noStrapLine,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBody,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 18 / TdSize.fsBody,
            ),
          ),
        ],
      ),
    );
  }
}
