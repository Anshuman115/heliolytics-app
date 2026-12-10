import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_validator.dart';
import 'package:heliolytics/app/data/services/strap/auth/strap_pairing.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator.dart';
import 'package:heliolytics/ui/components/helio_primary_button.dart';
import 'package:heliolytics/ui/components/helio_text_field.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';

/// The setup gate: the router leaves this screen once a key exists.
class SetupAuthKeyScreen extends ConsumerWidget {
  const SetupAuthKeyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AuthKeyForm(
      appBar: const HelioTopBar(),
      onSave: ref.read(strapPairingProvider).saveAuthKey,
    );
  }
}

class SettingsAuthKeyScreen extends ConsumerWidget {
  const SettingsAuthKeyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AuthKeyForm(
      appBar: const HelioTopBar(showBack: true, title: 'Auth Key'),
      onSave: (key) async {
        final orchestrator = ref.read(syncOrchestratorProvider.notifier);
        await ref.read(strapPairingProvider).saveAuthKey(key);
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Amazfit auth key saved')));
        Get.back<void>();
        unawaited(orchestrator.scheduleAutoConnect());
      },
    );
  }
}

class AuthKeyForm extends StatefulWidget {
  const AuthKeyForm({super.key, required this.appBar, required this.onSave});

  final PreferredSizeWidget appBar;

  /// Stores a key that passed validation.
  final Future<void> Function(String key) onSave;

  @override
  State<AuthKeyForm> createState() => _AuthKeyFormState();
}

class _AuthKeyFormState extends State<AuthKeyForm> {
  final _keyCtrl = TextEditingController();
  String? _keyError;
  bool _saving = false;
  bool _obscureKey = true;

  @override
  void dispose() {
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final key = _keyCtrl.text.trim();
    final keyReason = AuthKeyValidator.validate(key);
    setState(() => _keyError = keyReason);
    if (keyReason != null) return;

    setState(() => _saving = true);
    try {
      await widget.onSave(key);
    } catch (e) {
      AppLogger.instance.log('Saving auth key failed', tag: 'auth_key', error: e);
      if (mounted) {
        setState(() => _keyError = 'Could not save the key. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.appBar,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(HelioSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('AMAZFIT AUTH KEY', style: HelioTypography.sectionTitle),
            const SizedBox(height: HelioSpacing.sm),
            Text(
              'Enter the 32-character hexadecimal key associated with your Amazfit device.',
              style: HelioTypography.bodyMuted,
            ),
            const SizedBox(height: HelioSpacing.lg),
            HelioTextField(
              controller: _keyCtrl,
              hint: '32-character hexadecimal key',
              maxLength: 32,
              hexOnly: true,
              obscureText: _obscureKey,
              errorText: _keyError,
              suffix: IconButton(
                tooltip: _obscureKey ? 'Show key' : 'Hide key',
                icon: Icon(
                  _obscureKey
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _obscureKey = !_obscureKey),
              ),
            ),
            const SizedBox(height: HelioSpacing.xl),
            HelioPrimaryButton(
              label: 'Save auth key',
              loading: _saving,
              onPressed: _save,
            ),
            const SizedBox(height: HelioSpacing.lg),
            Text(
              'Stored securely on this device. Saving a new key replaces the previous key.',
              textAlign: TextAlign.center,
              style: HelioTypography.bodyMuted,
            ),
          ],
        ),
      ),
    );
  }
}
