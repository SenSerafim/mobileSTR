import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';

/// Text input with a top label (not floating).
///
/// Grey fill, 56 height, focus → black 2px border, error → red border.
class DsInput extends StatelessWidget {
  const DsInput({
    this.controller,
    this.label,
    this.hint,
    this.helper,
    this.errorText,
    this.prefixIcon,
    this.suffixIcon,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.obscureText = false,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.maxLength,
    this.maxLines = 1,
    this.minLines,
    this.focusNode,
    super.key,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final String? helper;
  final String? errorText;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final bool obscureText;
  final bool enabled;
  final bool readOnly;
  final bool autofocus;
  final int? maxLength;
  final int maxLines;
  final int? minLines;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<AppColorsExt>();
    final textPrimary = ext?.textPrimary ?? AppColors.black;
    final textSecondary = ext?.textSecondary ?? AppColors.darkGrey;
    final border = ext?.border ?? AppColors.mist;
    const fill = AppColors.pageBg;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: AppTypography.headingSM.copyWith(color: textPrimary),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        TextFormField(
          controller: controller,
          focusNode: focusNode,
          onChanged: onChanged,
          onFieldSubmitted: onSubmitted,
          onTap: onTap,
          validator: validator,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          inputFormatters: inputFormatters,
          obscureText: obscureText,
          enabled: enabled,
          readOnly: readOnly,
          autofocus: autofocus,
          maxLength: maxLength,
          maxLines: obscureText ? 1 : maxLines,
          minLines: minLines,
          cursorColor: textPrimary,
          style: AppTypography.bodyLG.copyWith(color: textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            helperText: helper,
            errorText: errorText,
            filled: true,
            fillColor: fill,
            counterText: '',
            prefixIcon: prefixIcon == null
                ? null
                : Icon(prefixIcon, color: textSecondary, size: 20),
            suffixIcon: suffixIcon,
            border: _border(border, 1.5),
            enabledBorder: _border(border, 1.5),
            focusedBorder: _border(textPrimary, 2),
            errorBorder: _border(AppColors.danger, 1.5),
            focusedErrorBorder: _border(AppColors.danger, 2),
            disabledBorder: _border(border.withValues(alpha: 0.5), 1.5),
          ),
        ),
      ],
    );
  }

  OutlineInputBorder _border(Color c, double w) => OutlineInputBorder(
        borderRadius: AppRadii.borderMd,
        borderSide: BorderSide(color: c, width: w),
      );
}
