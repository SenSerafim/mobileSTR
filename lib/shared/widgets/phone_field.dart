import 'package:flutter/material.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';

import 'package:str_mobile/core/config/app_constants.dart';
import 'package:str_mobile/shared/widgets/app_input.dart';

class PhoneField extends StatelessWidget {
  PhoneField({
    required this.controller,
    this.label = 'Телефон',
    this.errorText,
    this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String? errorText;
  final ValueChanged<String>? onChanged;

  final _formatter = MaskTextInputFormatter(
    mask: AppConstants.phoneMaskRu,
    filter: {'#': RegExp('[0-9]')},
  );

  @override
  Widget build(BuildContext context) {
    return AppInput(
      controller: controller,
      label: label,
      hint: AppConstants.phoneMaskRu.replaceAll('#', '0'),
      errorText: errorText,
      keyboardType: TextInputType.phone,
      inputFormatters: [_formatter],
      onChanged: onChanged,
    );
  }

  /// Normalizes masked value to `+7\d{10}` for API.
  static String normalize(String masked) {
    final digits = masked.replaceAll(RegExp('[^0-9]'), '');
    if (digits.isEmpty) return '';
    if (digits.startsWith('7') && digits.length == 11) return '+$digits';
    if (digits.startsWith('8') && digits.length == 11) {
      return '+7${digits.substring(1)}';
    }
    if (digits.length == 10) return '+7$digits';
    return '+$digits';
  }
}
