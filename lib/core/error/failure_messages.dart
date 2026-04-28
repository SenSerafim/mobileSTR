import 'package:str_mobile/core/error/failure.dart';

/// Human-readable Russian message for a domain [Failure]. Use this in
/// SnackBars, error banners, and empty-error states — never surface the
/// raw `Failure.toString()` or internal `code` to the user.
String failureMessage(Failure failure, {String fallback = 'Что-то пошло не так'}) {
  return switch (failure) {
    NetworkFailure() => 'Нет подключения к интернету',
    TimeoutFailure() => 'Сервер не отвечает, попробуйте позже',
    UnauthorizedFailure() => 'Нужно войти заново',
    ForbiddenFailure(:final code) => _forbiddenMessage(code),
    NotFoundFailure() => 'Не найдено',
    ValidationFailure(:final errors) => errors.values
            .expand((e) => e)
            .firstOrNull ??
        'Проверьте введённые данные',
    ServerFailure(:final code, :final message) =>
      _serverMessage(code, message),
    UnknownFailure() => fallback,
  };
}

String _forbiddenMessage(String? code) {
  switch (code) {
    case 'phone_not_verified':
      return 'Подтвердите номер телефона, чтобы оформить заявку';
    default:
      return 'Недостаточно прав';
  }
}

String _serverMessage(String code, String message) {
  switch (code) {
    case 'city_required':
      return 'Выберите город перед оформлением заявки';
    case 'phone_required':
      return 'Укажите номер телефона';
    case 'no_masters_in_city':
      return 'В вашем городе пока нет свободных мастеров. Мы сообщим, как только появится';
    case 'banner_limit_exceeded':
      return 'Превышен лимит баннеров';
    case 'story_limit_exceeded':
      return 'Превышен лимит историй';
    default:
      // Бэк периодически возвращает technical-сообщения через
      // INTERNAL_ERROR/HTTP_ERROR. Маппим частые тексты в понятные —
      // не пугаем пользователя «route not found» или «не удалось
      // определить франчайзи».
      final lower = message.toLowerCase();
      if (lower.contains('франчайзи')) {
        return 'Доставка в этом городе пока недоступна. Свяжитесь с поддержкой или выберите другой город';
      }
      if (lower.contains('route not found')) {
        return 'Раздел временно недоступен. Попробуйте позже';
      }
      return message.isNotEmpty ? message : 'Ошибка сервера';
  }
}
