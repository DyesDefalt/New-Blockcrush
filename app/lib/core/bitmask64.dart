/// Cross-platform unsigned 64-bit bitmask built strictly on 32-bit unsigned limbs.
///
/// Guarantees bit-exact parity across Dart VM (Android), `dart2js` (Web),
/// and TypeScript (Cloud Functions) with zero 64-bit shift literals.
final class BitMask64 {
  static const int _mask32 = 0xFFFFFFFF;
  static const int _mask16 = 0xFFFF;
  static const int _base16 = 65536;

  /// Lower 32 bits (bit indices 0..31). Always in `[0, 0xFFFFFFFF]`.
  final int lo;

  /// Upper 32 bits (bit indices 32..63). Always in `[0, 0xFFFFFFFF]`.
  final int hi;

  /// Creates an immutable 64-bit bitmask masking both halves to 32-bit unsigned.
  const BitMask64(int lo, int hi) : lo = lo & _mask32, hi = hi & _mask32;

  static const BitMask64 zero = BitMask64(0, 0);
  static const BitMask64 all = BitMask64(_mask32, _mask32);

  static const List<BitMask64> _rowMasks = [
    BitMask64(0x000000FF, 0x00000000),
    BitMask64(0x0000FF00, 0x00000000),
    BitMask64(0x00FF0000, 0x00000000),
    BitMask64(0xFF000000, 0x00000000),
    BitMask64(0x00000000, 0x000000FF),
    BitMask64(0x00000000, 0x0000FF00),
    BitMask64(0x00000000, 0x00FF0000),
    BitMask64(0x00000000, 0xFF000000),
  ];

  static const List<BitMask64> _colMasks = [
    BitMask64(0x01010101, 0x01010101),
    BitMask64(0x02020202, 0x02020202),
    BitMask64(0x04040404, 0x04040404),
    BitMask64(0x08080808, 0x08080808),
    BitMask64(0x10101010, 0x10101010),
    BitMask64(0x20202020, 0x20202020),
    BitMask64(0x40404040, 0x40404040),
    BitMask64(0x80808080, 0x80808080),
  ];

  /// Creates a mask with a single bit set at [bitIndex] (`0..63`).
  factory BitMask64.fromBit(int bitIndex) {
    if (bitIndex < 0 || bitIndex >= 64) {
      throw RangeError.range(bitIndex, 0, 63, 'bitIndex');
    }
    if (bitIndex < 32) {
      return BitMask64((1 << bitIndex) & _mask32, 0);
    }
    return BitMask64(0, (1 << (bitIndex - 32)) & _mask32);
  }

  /// Creates a mask from a 16-character (or shorter) hexadecimal string.
  factory BitMask64.fromHex(String hex) {
    var normalized = hex.trim().toLowerCase();
    if (normalized.startsWith('0x')) {
      normalized = normalized.substring(2);
    }
    if (normalized.isEmpty || normalized.length > 16) {
      throw FormatException('Invalid 64-bit hex string: "$hex"');
    }
    final padded = normalized.padLeft(16, '0');
    final hiPart = int.parse(padded.substring(0, 8), radix: 16);
    final loPart = int.parse(padded.substring(8, 16), radix: 16);
    return BitMask64(loPart, hiPart);
  }

  /// Reads 8 big-endian bytes starting at [offset] into a [BitMask64].
  factory BitMask64.fromBigEndianBytes(List<int> bytes, [int offset = 0]) {
    if (offset < 0 || offset + 8 > bytes.length) {
      throw RangeError('Need at least 8 bytes from offset $offset');
    }
    final hiPart =
        ((bytes[offset] & 0xFF) << 24) |
        ((bytes[offset + 1] & 0xFF) << 16) |
        ((bytes[offset + 2] & 0xFF) << 8) |
        (bytes[offset + 3] & 0xFF);
    final loPart =
        ((bytes[offset + 4] & 0xFF) << 24) |
        ((bytes[offset + 5] & 0xFF) << 16) |
        ((bytes[offset + 6] & 0xFF) << 8) |
        (bytes[offset + 7] & 0xFF);
    return BitMask64(loPart, hiPart);
  }

  /// Returns the bitmask for an entire row [y] (`0..7`).
  static BitMask64 rowMask(int y) {
    if (y < 0 || y >= 8) {
      throw RangeError.range(y, 0, 7, 'y');
    }
    return _rowMasks[y];
  }

  /// Returns the bitmask for an entire column [x] (`0..7`).
  static BitMask64 colMask(int x) {
    if (x < 0 || x >= 8) {
      throw RangeError.range(x, 0, 7, 'x');
    }
    return _colMasks[x];
  }

  bool get isZero => lo == 0 && hi == 0;
  bool get isNotZero => lo != 0 || hi != 0;

  /// Canonical 16-character lowercase hexadecimal representation (`hi` then `lo`).
  String toHex() {
    final hiHex = (hi & _mask32).toRadixString(16).padLeft(8, '0');
    final loHex = (lo & _mask32).toRadixString(16).padLeft(8, '0');
    return '$hiHex$loHex';
  }

  BitMask64 bitAnd(BitMask64 other) => BitMask64(lo & other.lo, hi & other.hi);

  BitMask64 bitOr(BitMask64 other) => BitMask64(lo | other.lo, hi | other.hi);

  BitMask64 bitXor(BitMask64 other) => BitMask64(lo ^ other.lo, hi ^ other.hi);

  BitMask64 bitNot() => BitMask64((~lo) & _mask32, (~hi) & _mask32);

  BitMask64 shiftLeft(int n) {
    if (n <= 0) return this;
    if (n >= 64) return zero;
    if (n >= 32) {
      return BitMask64(0, (lo << (n - 32)) & _mask32);
    }
    final newLo = (lo << n) & _mask32;
    final newHi = ((hi << n) | (lo >>> (32 - n))) & _mask32;
    return BitMask64(newLo, newHi);
  }

  BitMask64 shiftRightUnsigned(int n) {
    if (n <= 0) return this;
    if (n >= 64) return zero;
    if (n >= 32) {
      return BitMask64((hi >>> (n - 32)) & _mask32, 0);
    }
    final newLo = ((lo >>> n) | (hi << (32 - n))) & _mask32;
    final newHi = (hi >>> n) & _mask32;
    return BitMask64(newLo, newHi);
  }

  /// Returns true if bit index `i` (`0..63`) is set.
  bool getBitIndex(int i) {
    if (i < 0 || i >= 64) {
      throw RangeError.range(i, 0, 63, 'i');
    }
    if (i < 32) {
      return ((lo >>> i) & 1) != 0;
    }
    return ((hi >>> (i - 32)) & 1) != 0;
  }

  /// Returns true if cell `(x, y)` on an 8x8 board is set.
  bool getBit(int x, int y) {
    if (x < 0 || x >= 8 || y < 0 || y >= 8) {
      return false;
    }
    return getBitIndex(y * 8 + x);
  }

  /// Number of set bits (`0..64`).
  int get popCount => _popCount32(lo) + _popCount32(hi);

  /// Exact 64-bit unsigned multiplication `(a * b) mod 2^64` via 16-bit limbs.
  ///
  /// All intermediate sums stay strictly `< 2^35`, well within IEEE-754 53-bit
  /// safe integer precision for identical Dart VM, `dart2js`, and JS behavior.
  static BitMask64 multiply64(BitMask64 a, BitMask64 b) {
    final a0 = a.lo & _mask16;
    final a1 = (a.lo >>> 16) & _mask16;
    final a2 = a.hi & _mask16;
    final a3 = (a.hi >>> 16) & _mask16;

    final b0 = b.lo & _mask16;
    final b1 = (b.lo >>> 16) & _mask16;
    final b2 = b.hi & _mask16;
    final b3 = (b.hi >>> 16) & _mask16;

    final c0 = a0 * b0;
    final r0 = c0 % _base16;
    final carry1 = c0 ~/ _base16;

    final c1 = carry1 + a0 * b1 + a1 * b0;
    final r1 = c1 % _base16;
    final carry2 = c1 ~/ _base16;

    final c2 = carry2 + a0 * b2 + a1 * b1 + a2 * b0;
    final r2 = c2 % _base16;
    final carry3 = c2 ~/ _base16;

    final c3 = carry3 + a0 * b3 + a1 * b2 + a2 * b1 + a3 * b0;
    final r3 = c3 % _base16;

    return BitMask64(r0 + r1 * _base16, r2 + r3 * _base16);
  }

  /// Exact unsigned 64-bit modulo `this % divisor` for `1 <= divisor <= 2^31 - 1`.
  int modulo(int divisor) {
    if (divisor <= 0 || divisor > 0x7FFFFFFF) {
      throw RangeError.range(divisor, 1, 0x7FFFFFFF, 'divisor');
    }
    var rem = ((hi >>> 16) & _mask16) % divisor;
    rem = (rem * _base16 + (hi & _mask16)) % divisor;
    rem = (rem * _base16 + ((lo >>> 16) & _mask16)) % divisor;
    rem = (rem * _base16 + (lo & _mask16)) % divisor;
    return rem;
  }

  static int _popCount32(int value) {
    var v = value & _mask32;
    v = v - ((v >>> 1) & 0x55555555);
    v = (v & 0x33333333) + ((v >>> 2) & 0x33333333);
    v = (v + (v >>> 4)) & 0x0F0F0F0F;
    v = (v + (v >>> 8)) & 0x00FF00FF;
    v = (v + (v >>> 16)) & 0x0000FFFF;
    return v;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BitMask64 && lo == other.lo && hi == other.hi;

  @override
  int get hashCode => Object.hash(lo, hi);

  @override
  String toString() => 'BitMask64(0x${toHex()})';
}
