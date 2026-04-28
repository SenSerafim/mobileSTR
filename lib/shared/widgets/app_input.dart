import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:str_mobile/shared/widgets/brand/ds_input.dart';

/// Compatibility wrapper — delegates to brand [DsInput].
class AppInput extends StatelessWidget {
  const AppInput({
    required this.controller,
    this.label,
    this.hint,
    this.errorText,
    this.keyboardType,
    this.obscureText = false,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.inputFormatters,
    this.textInputAction,
    this.leading,
    this.trailing,
    this.maxLength,
    this.maxLines = 1,
    this.minLines,
    super.key,
  });

  final TextEditingController controller;
  final String? label;
  final String? hint;
  final String? errorText;
  final TextInputType? keyboardType;
  final bool obscureText;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;
  final Widget? leading;
  final Widget? trailing;
  final int? maxLength;
  final int maxLines;
  final int? minLines;

  @override
  Widget build(BuildContext context) {
    return DsInput(
      controller: controller,
      label: label,
      hint: hint,
      errorText: errorText,
      keyboardType: keyboardType,
      obscureText: obscureText,
      enabled: enabled,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      inputFormatters: inputFormatters,
      textInputAction: textInputAction,
      suffixIcon: trailing,
      maxLength: maxLength,
      maxLines: maxLines,
      minLines: minLines,
    );
  }
}
