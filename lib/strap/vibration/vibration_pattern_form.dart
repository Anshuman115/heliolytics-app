import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/strap/link/band_session_provider.dart';
import 'package:heliolytics/strap/link/band_session_state.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';

/// Editor for one vibration pattern. "Test now" plays the edited pattern on the
/// strap as [type]; "Save" hands the validated pattern to [onSave].
class VibrationPatternForm extends ConsumerStatefulWidget {
  final VibrationPattern initial;
  final VibrationPattern defaultPattern;
  final int type;
  final String hint;
  final Future<void> Function(VibrationPattern pattern) onSave;

  const VibrationPatternForm({
    super.key,
    required this.initial,
    required this.defaultPattern,
    required this.type,
    required this.hint,
    required this.onSave,
  });

  @override
  ConsumerState<VibrationPatternForm> createState() =>
      _VibrationPatternFormState();
}

class _VibrationPatternFormState extends ConsumerState<VibrationPatternForm> {
  final _fields = <TextEditingController>[];
  var _dirty = false;
  var _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _seed(widget.initial);
  }

  @override
  void didUpdateWidget(VibrationPatternForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dirty && oldWidget.initial != widget.initial) {
      _seed(widget.initial);
    }
  }

  @override
  void dispose() {
    for (final c in _fields) {
      c.dispose();
    }
    super.dispose();
  }

  void _seed(VibrationPattern pattern) {
    for (final c in _fields) {
      c.dispose();
    }
    _fields
      ..clear()
      ..addAll(
        pattern.onOffMs.map((v) => TextEditingController(text: v.toString())),
      );
  }

  VibrationPattern? _parse() {
    final ms = <int>[];
    for (final c in _fields) {
      final v = int.tryParse(c.text.trim());
      if (v == null) return null;
      ms.add(v);
    }
    return VibrationPattern.tryFrom(ms);
  }

  Future<void> _test(VibrationPattern pattern) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(bandSessionProvider.notifier)
          .withLink(
            BandSessionOp.motorProof,
            (link) => VibrationPatternService(log: _log).testBuzz(
              link,
              type: widget.type,
              pattern: pattern,
            ),
          );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _log(String msg) =>
      AppLogger.instance.log(msg, tag: 'vibration_pattern_form');

  Future<void> _run(Future<void> Function(VibrationPattern) action) async {
    final parsed = _parse();
    if (parsed == null) return;
    await action(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final pairs = _fields.length ~/ 2;
    final parseError = _parse() == null && _fields.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.all(HelioSpacing.lg),
      children: [
        Text(widget.hint, style: HelioTypography.bodyMuted.copyWith(fontSize: 13)),
        const SizedBox(height: HelioSpacing.md),
        for (var i = 0; i < pairs; i++) _pairRow(i),
        const SizedBox(height: HelioSpacing.md),
        Row(
          children: [
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                        _dirty = true;
                        _fields
                          ..add(TextEditingController(text: '100'))
                          ..add(TextEditingController(text: '200'));
                      }),
              child: const Text('Add pair'),
            ),
            const SizedBox(width: HelioSpacing.sm),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                        _dirty = false;
                        _seed(widget.defaultPattern);
                      }),
              child: const Text('Reset'),
            ),
          ],
        ),
        const SizedBox(height: HelioSpacing.sm),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : () => _run(_test),
                child: Text(_busy ? 'Testing…' : 'Test now'),
              ),
            ),
            const SizedBox(width: HelioSpacing.sm),
            Expanded(
              child: FilledButton(
                onPressed: _busy ? null : () => _run(widget.onSave),
                child: const Text('Save'),
              ),
            ),
          ],
        ),
        if (parseError || _error != null) ...[
          const SizedBox(height: HelioSpacing.md),
          Text(
            _error ??
                'Enter valid ON/OFF ms pairs '
                    '(${VibrationPattern.minMs}–${VibrationPattern.maxMs})',
            style: HelioTypography.bodyMuted.copyWith(color: HelioColors.error),
          ),
        ],
      ],
    );
  }

  Widget _pairRow(int pairIdx) {
    return Padding(
      padding: const EdgeInsets.only(bottom: HelioSpacing.sm),
      child: Row(
        children: [
          Expanded(child: _msField(_fields[pairIdx * 2], 'ON (ms)')),
          const SizedBox(width: HelioSpacing.sm),
          Expanded(child: _msField(_fields[pairIdx * 2 + 1], 'OFF (ms)')),
          IconButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                      _dirty = true;
                      final start = pairIdx * 2;
                      if (start + 1 >= _fields.length) return;
                      _fields[start].dispose();
                      _fields[start + 1].dispose();
                      _fields.removeAt(start + 1);
                      _fields.removeAt(start);
                    }),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  Widget _msField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      style: HelioTypography.body,
      onChanged: (_) => _dirty = true,
      decoration: InputDecoration(labelText: label),
    );
  }
}
