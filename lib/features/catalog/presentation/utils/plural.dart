/// Russian pluralization helper: returns `one` for 1, 21, 31; `few` for 2-4,
/// 22-24; `many` otherwise (5-20, 11-14, 0, …).
String plural(int n, String one, String few, String many) {
  final abs = n.abs();
  final mod10 = abs % 10;
  final mod100 = abs % 100;
  if (mod10 == 1 && mod100 != 11) return one;
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 10 || mod100 >= 20)) return few;
  return many;
}

/// Rounded percent discount given current and old price. Returns 0 if no
/// discount or invalid input.
int discountPercent(double price, double old) {
  if (old <= 0 || price >= old) return 0;
  return (((old - price) / old) * 100).round();
}
