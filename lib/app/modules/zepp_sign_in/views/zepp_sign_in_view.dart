// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/controllers/zepp_sign_in_controller.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_sign_in_copy.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_sign_in_parts.dart';

/// Strap › Zepp sign-in: signs in once to fetch the strap's auth key and
/// returns it to the page that opened this one.
///
/// The password lives in its text field only. It is passed to the controller
/// for one request and cleared as soon as the account answers.
class ZeppSignInView extends StatefulWidget {
  const ZeppSignInView({super.key});

  /// The keys of the buttons the tests tap.
  static const Key signInKey = ValueKey('zepp-sign-in');
  static const Key useKeyKey = ValueKey('zepp-use-key');
  static const Key anotherAccountKey = ValueKey('zepp-another-account');
  static const Key byHandKey = ValueKey('zepp-by-hand');

  @override
  State<ZeppSignInView> createState() => _ZeppSignInViewState();
}

class _ZeppSignInViewState extends State<ZeppSignInView> {
  final ZeppSignInController _controller = Get.find<ZeppSignInController>();
  late final TextEditingController _email = TextEditingController(
    text: _controller.email.value,
  );
  final TextEditingController _password = TextEditingController();
  bool _obscured = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await _controller.signIn(_password.text);
    if (!mounted) return;
    // Once the account answers the password has done its job.
    if (_controller.account.value != null) _password.clear();
  }

  void _leave() {
    if (_controller.leave()) Get.back<void>();
  }

  void _useKey() {
    final key = _controller.takeKey();
    if (key != null) Get.back<String>(result: key);
  }

  void _useAnotherAccount() {
    _email.clear();
    _password.clear();
    _controller.useAnotherAccount();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final controller = _controller;
      final state = controller.state;
      final failed = switch (state) {
        ZeppSignInPageState.wrongPassword ||
        ZeppSignInPageState.noConnection ||
        ZeppSignInPageState.noStrap ||
        ZeppSignInPageState.noKey => true,
        _ => false,
      };
      return DayTone(
        state: failed ? TdDayState.off : TdDayState.on,
        child: TdScreen(
          bottom: _Actions(
            state: state,
            canSignIn: controller.canSignIn,
            onSignIn: () => unawaited(_signIn()),
            onUseKey: _useKey,
            onAnotherAccount: _useAnotherAccount,
            onByHand: _leave,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              ZeppCloseBar(onClose: _leave),
              if (state == ZeppSignInPageState.noConnection)
                TdBanner(
                  icon: TdIcons.wifiOff,
                  title: ZeppSignInCopy.offlineTitle,
                  subtitle: ZeppSignInCopy.offlineSubtitle,
                  actionLabel: ZeppSignInCopy.retry,
                  onAction: () => unawaited(_signIn()),
                ),
              ZeppHero(state: state, deviceName: controller.device?.name),
              ..._body(controller, state),
            ],
          ),
        ),
      );
    });
  }

  List<Widget> _body(
    ZeppSignInController controller,
    ZeppSignInPageState state,
  ) {
    switch (state) {
      case ZeppSignInPageState.form:
      case ZeppSignInPageState.signingIn:
      case ZeppSignInPageState.wrongPassword:
      case ZeppSignInPageState.noConnection:
        return [
          ZeppFormCard(
            email: _email,
            password: _password,
            enabled: state != ZeppSignInPageState.signingIn,
            wrongPassword: state == ZeppSignInPageState.wrongPassword,
            obscured: _obscured,
            onToggleObscured: () => setState(() => _obscured = !_obscured),
            onEmailChanged: controller.setEmail,
            onPasswordChanged: (value) =>
                controller.setPasswordFilled(value.isNotEmpty),
            onSubmit: () => unawaited(_signIn()),
          ),
          if (state != ZeppSignInPageState.signingIn) const ZeppInfoLine(),
        ];
      case ZeppSignInPageState.found:
        return [
          ZeppDetailsCard(
            device: controller.device!,
            keyText: controller.shownKey,
            revealed: controller.keyRevealed.value,
            onToggleKey: controller.toggleKeyRevealed,
          ),
        ];
      case ZeppSignInPageState.noKey:
        return [
          ZeppDetailsCard(
            device: controller.device!,
            keyText: null,
            revealed: false,
            onToggleKey: controller.toggleKeyRevealed,
          ),
        ];
      case ZeppSignInPageState.noStrap:
        return const [ZeppNoStrapCard()];
    }
  }
}

/// The buttons and the line under them, pinned above the keyboard.
class _Actions extends StatelessWidget {
  const _Actions({
    required this.state,
    required this.canSignIn,
    required this.onSignIn,
    required this.onUseKey,
    required this.onAnotherAccount,
    required this.onByHand,
  });

  final ZeppSignInPageState state;
  final bool canSignIn;
  final VoidCallback onSignIn;
  final VoidCallback onUseKey;
  final VoidCallback onAnotherAccount;
  final VoidCallback onByHand;

  @override
  Widget build(BuildContext context) {
    final (buttons, footer) = switch (state) {
      ZeppSignInPageState.form => (
        [
          TdButton(
            key: ZeppSignInView.signInKey,
            label: ZeppSignInCopy.signIn,
            icon: TdIcons.logIn,
            disabled: !canSignIn,
            onPressed: onSignIn,
          ),
        ],
        ZeppSignInCopy.passwordFooter,
      ),
      ZeppSignInPageState.signingIn => (
        [
          const TdButton(
            key: ZeppSignInView.signInKey,
            label: ZeppSignInCopy.signingIn,
            icon: TdIcons.loader,
            kind: ButtonKind.secondary,
          ),
        ],
        ZeppSignInCopy.finding,
      ),
      ZeppSignInPageState.found => (
        [
          TdButton(
            key: ZeppSignInView.useKeyKey,
            label: ZeppSignInCopy.useKey,
            icon: TdIcons.link,
            onPressed: onUseKey,
          ),
          TdButton(
            key: ZeppSignInView.anotherAccountKey,
            label: ZeppSignInCopy.useAnotherAccount,
            kind: ButtonKind.secondary,
            onPressed: onAnotherAccount,
          ),
        ],
        null,
      ),
      ZeppSignInPageState.wrongPassword => (
        [
          TdButton(
            key: ZeppSignInView.signInKey,
            label: ZeppSignInCopy.signInAgain,
            icon: TdIcons.logIn,
            disabled: !canSignIn,
            onPressed: onSignIn,
          ),
        ],
        ZeppSignInCopy.passwordFooter,
      ),
      ZeppSignInPageState.noConnection => (
        [
          TdButton(
            key: ZeppSignInView.signInKey,
            label: ZeppSignInCopy.tryAgain,
            icon: TdIcons.refreshCw,
            disabled: !canSignIn,
            onPressed: onSignIn,
          ),
        ],
        ZeppSignInCopy.passwordFooter,
      ),
      ZeppSignInPageState.noStrap => (
        [
          TdButton(
            key: ZeppSignInView.anotherAccountKey,
            label: ZeppSignInCopy.useAnotherAccount,
            icon: TdIcons.user,
            onPressed: onAnotherAccount,
          ),
          TdButton(
            key: ZeppSignInView.byHandKey,
            label: ZeppSignInCopy.enterByHand,
            kind: ButtonKind.secondary,
            onPressed: onByHand,
          ),
        ],
        ZeppSignInCopy.linkFirst,
      ),
      ZeppSignInPageState.noKey => (
        [
          TdButton(
            key: ZeppSignInView.anotherAccountKey,
            label: ZeppSignInCopy.useAnotherAccount,
            kind: ButtonKind.secondary,
            onPressed: onAnotherAccount,
          ),
        ],
        ZeppSignInCopy.checkLinked,
      ),
    };
    final colors = context.td;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp12,
      children: [
        ...buttons,
        if (footer != null)
          Text(
            footer,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 13 / TdSize.fsXs,
            ),
          ),
      ],
    );
  }
}
