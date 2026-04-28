import 'dart:math';

final Random _rng = Random.secure();

/// Generates a UUIDv4-shaped client-side idempotency key for POST requests
/// that must be deduplicated on the server. Pair with the `Idempotency-Key`
/// header on order/action endpoints so double-taps, retries, or packet
/// duplicates never trigger a second side effect.
String newIdempotencyKey() {
  final bytes = List<int>.generate(16, (_) => _rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // v4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant
  String h(int i) => bytes[i].toRadixString(16).padLeft(2, '0');
  return '${h(0)}${h(1)}${h(2)}${h(3)}-'
      '${h(4)}${h(5)}-'
      '${h(6)}${h(7)}-'
      '${h(8)}${h(9)}-'
      '${h(10)}${h(11)}${h(12)}${h(13)}${h(14)}${h(15)}';
}
