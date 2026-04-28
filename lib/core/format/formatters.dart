import 'package:intl/intl.dart';

final NumberFormat _priceFormat = NumberFormat.decimalPattern('ru_RU');

/// Formats a numeric price as `"1 299 ₽"` with Russian thin-space grouping.
/// Fractional part is dropped — the marketplace stores whole-rouble prices.
String formatPrice(num value) => '${_priceFormat.format(value.round())} ₽';

/// Formats a numeric price WITHOUT the currency suffix. Useful for rendering
/// struck-through old prices, per-unit snippets, or combined-quantity strings
/// where the `₽` sign is added separately.
String formatPriceRaw(num value) => _priceFormat.format(value.round());
