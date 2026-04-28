import 'package:str_mobile/core/config/app_constants.dart';
import 'package:str_mobile/shared/widgets/phone_field.dart';

/// Client-side mirrors of backend DTO rules (libs/common +
/// services/<svc>/**/dto/*). Kept centralised so every form validates the
/// same way the NestJS microservice will. Each function returns `null`
/// when the input is valid, or a short Russian error message otherwise.

String? validatePhone(String raw) {
  final normalized = PhoneField.normalize(raw);
  if (!RegExp(AppConstants.phoneRegex).hasMatch(normalized)) {
    return 'Введите корректный номер';
  }
  return null;
}

/// Optional phone: blank is allowed (e.g. lead/rental forms where the
/// backend field is `@IsOptional()`), but if provided it must match
/// `+7XXXXXXXXXX`.
String? validateOptionalPhone(String raw) {
  if (PhoneField.normalize(raw).isEmpty) return null;
  return validatePhone(raw);
}

String? validatePassword(String password) {
  if (password.length < AppConstants.passwordMinLength) {
    return 'Минимум ${AppConstants.passwordMinLength} символов';
  }
  if (password.length > AppConstants.passwordMaxLength) {
    return 'Пароль слишком длинный';
  }
  if (!RegExp(AppConstants.passwordRegex).hasMatch(password)) {
    return AppConstants.passwordHint;
  }
  return null;
}

String? validatePasswordConfirmation(String password, String confirmation) {
  if (confirmation.isEmpty) return 'Повторите пароль';
  if (password != confirmation) return 'Пароли не совпадают';
  return null;
}

String? validateEmail(String email) {
  final trimmed = email.trim();
  if (trimmed.isEmpty) return 'Введите email';
  if (!RegExp(AppConstants.emailRegex).hasMatch(trimmed)) {
    return 'Некорректный email';
  }
  return null;
}

String? validateOptionalEmail(String email) {
  if (email.trim().isEmpty) return null;
  return validateEmail(email);
}

/// Minimum 1 character (matches backend `RegisterDto.@MinLength(1)` in
/// services/auth-service/src/modules/password-auth/dto/register.dto.ts). Any
/// stricter rule here would create phantom client-side rejections.
String? validateName(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return 'Введите имя';
  return null;
}

/// Required non-empty string with an optional upper bound. Mirrors
/// `@IsString()` plus `@MaxLength(max)` on the backend.
String? validateRequired(
  String value, {
  String emptyMessage = 'Заполните поле',
  int? maxLength,
}) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return emptyMessage;
  if (maxLength != null && trimmed.length > maxLength) {
    return 'Не более $maxLength символов';
  }
  return null;
}

/// Optional free-text (e.g. comments). Only enforces the upper bound —
/// blank is always valid. Default 2000 matches the review/lead ceilings
/// used backend-side; pass a different value for other DTOs.
String? validateMaxLength(String value, {int maxLength = 2000}) {
  if (value.length > maxLength) return 'Не более $maxLength символов';
  return null;
}

/// RF passport series — exactly 4 digits. Matches
/// user-service master-application `^\d{4}$`.
String? validatePassportSeries(String value) {
  if (value.isEmpty) return 'Серия обязательна';
  if (!RegExp(r'^\d{4}$').hasMatch(value)) return 'Серия — 4 цифры';
  return null;
}

/// RF passport number — exactly 6 digits. Matches
/// user-service master-application `^\d{6}$`.
String? validatePassportNumber(String value) {
  if (value.isEmpty) return 'Номер обязателен';
  if (!RegExp(r'^\d{6}$').hasMatch(value)) return 'Номер — 6 цифр';
  return null;
}

/// INN — 12 digits for individual/self-employed/IP, 10 digits for a
/// legal entity, matching the branch inside user-service master-app.
String? validateInn(String value, {required bool legalEntity}) {
  if (value.isEmpty) return 'ИНН обязателен';
  final re = legalEntity ? RegExp(r'^\d{10}$') : RegExp(r'^\d{12}$');
  if (!re.hasMatch(value)) {
    return legalEntity ? 'ИНН — 10 цифр' : 'ИНН — 12 цифр';
  }
  return null;
}

/// Rating validator for review DTOs: 0.5..5.0.
/// Matches order-service CreateReviewDto `@Min(0.5) @Max(5)` with
/// `@IsNumber({maxDecimalPlaces: 1})`.
String? validateRating(double value) {
  if (value < AppConstants.minRating) {
    return 'Минимум ${AppConstants.minRating}';
  }
  if (value > AppConstants.maxRating) {
    return 'Максимум ${AppConstants.maxRating}';
  }
  return null;
}
