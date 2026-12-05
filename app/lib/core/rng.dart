import 'bitmask64.dart';

/// Deterministic `xorshift64*` PRNG built strictly on [BitMask64] 32-bit limbs.
///
/// Produces identical output across Dart VM, `dart2js`, and TypeScript.
final class DeterministicRng {
  /// Non-zero fallback seed (`0x9E3779B97F4A7C15`) used whenever input seed is 0.
  static const BitMask64 defaultSeed = BitMask64(0x7F4A7C15, 0x9E3779B9);

  /// Standard `xorshift64*` multiplier (`0x2545F4914F6CDD1D` / `2685821657736338717`).
  static const BitMask64 multiplier = BitMask64(0x4F6CDD1D, 0x2545F491);

  static const double _invPow2To53 = 1.0 / 9007199254740992.0;

  BitMask64 _state;

  DeterministicRng(BitMask64 seed)
      : _state = seed.isZero ? defaultSeed : seed;

  factory DeterministicRng.fromHex(String seedHex) =>
      DeterministicRng(BitMask64.fromHex(seedHex));

  /// Current internal PRNG state.
  BitMask64 get state => _state;

  /// Advances state and returns the next unsigned 64-bit output.
  BitMask64 nextU64() {
    var x = _state;
    x = x.bitXor(x.shiftRightUnsigned(12));
    x = x.bitXor(x.shiftLeft(25));
    x = x.bitXor(x.shiftRightUnsigned(27));
    _state = x;
    return BitMask64.multiply64(x, multiplier);
  }

  /// Returns an integer in `[0, maxExclusive)` using exact unsigned 64-bit modulo.
  int nextInt(int maxExclusive) {
    if (maxExclusive <= 0) {
      throw RangeError.value(maxExclusive, 'maxExclusive', 'Must be > 0');
    }
    return nextU64().modulo(maxExclusive);
  }

  /// Returns a double in `[0.0, 1.0)` using the top 53 bits of [nextU64].
  double nextDouble() {
    final u = nextU64();
    final top53 = u.hi * 2097152 + (u.lo >>> 11);
    return top53 * _invPow2To53;
  }
}
