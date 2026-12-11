// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/cloud_api/controllers/cloud_api_controller.dart';
import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_copy.dart';

/// The base URL field: the caption, the editable value and its rule.
class CloudApiUrlField extends StatelessWidget {
  const CloudApiUrlField({super.key, required this.controller});

  final CloudApiController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final issue = controller.parseIssue.value == CloudApiParseIssue.url;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        _Caption(
          label: CloudApiCopy.baseUrlCaption,
          color: issue ? colors.acx : colors.mut,
        ),
        SizedBox(height: 21, child: _UrlValue(controller: controller)),
        _Rule(color: issue ? colors.acx : colors.line),
        if (issue) const _FieldError(CloudApiCopy.urlIssue),
      ],
    );
  }
}

/// The phone key field: the caption, the masked value, the eye and its rule.
class CloudApiKeyField extends StatelessWidget {
  const CloudApiKeyField({super.key, required this.controller});

  final CloudApiController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final issue = controller.parseIssue.value == CloudApiParseIssue.key;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        _Caption(
          label: CloudApiCopy.phoneKeyCaption,
          color: issue ? colors.acx : colors.mut,
        ),
        SizedBox(height: 34, child: _KeyValue(controller: controller)),
        _Rule(color: issue ? colors.acx : colors.line),
        if (issue) const _FieldError(CloudApiCopy.keyIssue),
      ],
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      maxLines: 1,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsCaption,
        fontWeight: TdWeight.fwMedium,
        letterSpacing: 1.4,
        color: color,
        height: 14 / TdSize.fsCaption,
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(height: 1, color: color);
  }
}

class _FieldError extends StatelessWidget {
  const _FieldError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp5,
      children: [
        Icon(TdIcons.circleAlert, size: 13, color: colors.acx),
        Flexible(
          child: Text(
            message,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwMedium,
              color: colors.acx,
              height: 15 / TdSize.fsSm,
            ),
          ),
        ),
      ],
    );
  }
}

class _UrlValue extends StatefulWidget {
  const _UrlValue({required this.controller});

  final CloudApiController controller;

  @override
  State<_UrlValue> createState() => _UrlValueState();
}

class _UrlValueState extends State<_UrlValue> {
  late final TextEditingController _text = TextEditingController(
    text: widget.controller.url.value,
  );
  late final Worker _worker;

  @override
  void initState() {
    super.initState();
    _worker = ever(widget.controller.url, _sync);
  }

  @override
  void dispose() {
    _worker.dispose();
    _text.dispose();
    super.dispose();
  }

  void _sync(String value) {
    if (_text.text == value) return;
    _text.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final issue = widget.controller.parseIssue.value == CloudApiParseIssue.url;
    return TextField(
      controller: _text,
      onChanged: widget.controller.setUrl,
      cursorColor: colors.ac,
      maxLines: 1,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsValue,
        fontWeight: TdWeight.fwBold,
        letterSpacing: -0.6,
        color: issue ? colors.acx : colors.ink,
        height: 21 / TdSize.fsValue,
      ),
      decoration: _bareInput,
    );
  }
}

class _KeyValue extends StatefulWidget {
  const _KeyValue({required this.controller});

  final CloudApiController controller;

  @override
  State<_KeyValue> createState() => _KeyValueState();
}

class _KeyValueState extends State<_KeyValue> {
  late final TextEditingController _text = TextEditingController(
    text: widget.controller.apiKey.value,
  );
  late final Worker _worker;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _worker = ever(widget.controller.apiKey, _sync);
  }

  @override
  void dispose() {
    _worker.dispose();
    _text.dispose();
    super.dispose();
  }

  void _sync(String value) {
    if (_text.text == value) return;
    _text.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  void _toggle() => setState(() => _visible = !_visible);

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final issue = widget.controller.parseIssue.value == CloudApiParseIssue.key;
    final color = issue ? colors.acx : colors.ink;
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsH3,
      fontWeight: TdWeight.fwBold,
      letterSpacing: -0.6,
      color: color,
      height: 24 / TdSize.fsH3,
    );
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: _visible
              ? TextField(
                  controller: _text,
                  onChanged: widget.controller.setApiKey,
                  cursorColor: colors.ac,
                  maxLines: 1,
                  style: style,
                  decoration: _bareInput,
                )
              : GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _toggle,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      CloudApiCopy.maskKey(widget.controller.apiKey.value),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                ),
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggle,
          child: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.well,
              borderRadius: BorderRadius.circular(TdSize.rPill),
            ),
            child: Icon(
              _visible ? TdIcons.eyeOff : TdIcons.eye,
              size: 16,
              color: colors.ink,
            ),
          ),
        ),
      ],
    );
  }
}

const InputDecoration _bareInput = InputDecoration(
  isDense: true,
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
  disabledBorder: InputBorder.none,
  errorBorder: InputBorder.none,
  contentPadding: EdgeInsets.zero,
);
