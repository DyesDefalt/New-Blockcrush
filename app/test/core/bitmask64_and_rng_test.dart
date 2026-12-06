import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/core/core.dart';

void main() {
  group('BitMask64', () {
    test('fromBit and getBit cover all 64 bits accurately', () {
      for (var i = 0; i < 64; i++) {
        final mask = BitMask64.fromBit(i);
        expect(mask.popCount, 1);
        expect(mask.getBitIndex(i), isTrue);
        expect(mask.getBit(i % 8, i ~/ 8), isTrue);
        if (i > 0) expect(mask.getBitIndex(i - 1), isFalse);
        if (i < 63) expect(mask.getBitIndex(i + 1), isFalse);
      }
      expect(BitMask64.zero.popCount, 0);
      expect(BitMask64.all.popCount, 64);
    });

    test('hex round-trip and big-endian byte decoding', () {
      const hex = '9e3779b97f4a7c15';
      final mask = BitMask64.fromHex(hex);
      expect(mask.hi, 0x9E3779B9);
      expect(mask.lo, 0x7F4A7C15);
      expect(mask.toHex(), hex);

      final fromBytes = BitMask64.fromBigEndianBytes([
        0x9E,
        0x37,
        0x79,
        0xB9,
        0x7F,
        0x4A,
        0x7C,
        0x15,
      ]);
      expect(fromBytes, mask);
    });

    test('shiftLeft and shiftRightUnsigned cross 32-bit boundary identically to BigInt', () {
      final samples = [
        BitMask64.fromHex('0000000000000001'),
        BitMask64.fromHex('8000000000000000'),
        BitMask64.fromHex('9e3779b97f4a7c15'),
        BitMask64.fromHex('fedcba9876543210'),
        BitMask64.all,
      ];
      final mask64 = (BigInt.one << 64) - BigInt.one;

      for (final m in samples) {
        final big = BigInt.parse(m.toHex(), radix: 16);
        for (final shift in [0, 1, 7, 12, 25, 27, 31, 32, 33, 48, 63, 64]) {
          final expectedL = shift >= 64
              ? BigInt.zero
              : ((big << shift) & mask64);
          final expectedR = shift >= 64 ? BigInt.zero : (big >> shift);
          expect(
            m.shiftLeft(shift).toHex(),
            expectedL.toRadixString(16).padLeft(16, '0'),
            reason: 'shiftLeft($shift) on ${m.toHex()}',
          );
          expect(
            m.shiftRightUnsigned(shift).toHex(),
            expectedR.toRadixString(16).padLeft(16, '0'),
            reason: 'shiftRightUnsigned($shift) on ${m.toHex()}',
          );
        }
      }
    });

    test('multiply64 and modulo match BigInt unsigned 64-bit arithmetic', () {
      final mask64 = (BigInt.one << 64) - BigInt.one;
      final pairs = [
        ('ffffffffffffffff', 'ffffffffffffffff'),
        ('9e3779b97f4a7c15', '2545f4914f6cdd1d'),
        ('123456789abcdef0', '0fedcba987654321'),
        ('00000000ffffffff', '0000000100000001'),
        ('8000000080000000', '8000000080000001'),
      ];

      for (final (ah, bh) in pairs) {
        final a = BitMask64.fromHex(ah);
        final b = BitMask64.fromHex(bh);
        final expected =
            (BigInt.parse(ah, radix: 16) * BigInt.parse(bh, radix: 16)) &
            mask64;
        expect(
          BitMask64.multiply64(a, b).toHex(),
          expected.toRadixString(16).padLeft(16, '0'),
        );

        final bigA = BigInt.parse(ah, radix: 16);
        for (final mod in [1, 2, 6, 21, 997, 65536, 1000000, 0x7FFFFFFF]) {
          expect(a.modulo(mod), (bigA % BigInt.from(mod)).toInt());
        }
      }
    });

    test('rowMask and colMask have 8 bits and intersect in exactly 1 cell', () {
      for (var y = 0; y < 8; y++) {
        expect(BitMask64.rowMask(y).popCount, 8);
        for (var x = 0; x < 8; x++) {
          expect(BitMask64.colMask(x).popCount, 8);
          final inter = BitMask64.rowMask(y).bitAnd(BitMask64.colMask(x));
          expect(inter, BitMask64.fromBit(y * 8 + x));
        }
      }
    });
  });

  group('DeterministicRng', () {
    test('seed 0 falls back to 0x9e3779b97f4a7c15', () {
      final a = DeterministicRng(BitMask64.zero);
      final b = DeterministicRng(BitMask64.fromHex('9e3779b97f4a7c15'));
      for (var i = 0; i < 50; i++) {
        expect(a.nextU64(), b.nextU64());
      }
    });

    test('matches BigInt xorshift64* reference for 500 draws', () {
      final mask64 = (BigInt.one << 64) - BigInt.one;
      final mult = BigInt.parse('2545f4914f6cdd1d', radix: 16);
      var refState = BigInt.parse('123456789abcdef0', radix: 16);

      final rng = DeterministicRng.fromHex('123456789abcdef0');
      for (var i = 0; i < 500; i++) {
        refState = (refState ^ (refState >> 12)) & mask64;
        refState = (refState ^ ((refState << 25) & mask64)) & mask64;
        refState = (refState ^ (refState >> 27)) & mask64;
        final expected = (refState * mult) & mask64;
        expect(
          rng.nextU64().toHex(),
          expected.toRadixString(16).padLeft(16, '0'),
        );
      }
    });

    test('nextInt and nextDouble respect bounds', () {
      final rng = DeterministicRng.fromHex('abcdef0123456789');
      for (var i = 0; i < 200; i++) {
        final n = rng.nextInt(21);
        expect(n, inInclusiveRange(0, 20));
        final d = rng.nextDouble();
        expect(d, greaterThanOrEqualTo(0.0));
        expect(d, lessThan(1.0));
      }
    });
  });

  group('DailySeed', () {
    test('utcPlus7DateString respects UTC+7 midnight boundary', () {
      expect(
        utcPlus7DateString(DateTime.utc(2026, 12, 5, 16, 59, 59)),
        '2026-12-05',
      );
      expect(
        utcPlus7DateString(DateTime.utc(2026, 12, 5, 17, 0, 0)),
        '2026-12-06',
      );
    });

    test('computeDailySeed is deterministic and differs across dates', () {
      expect(Tuning.dailySalt, 'kubosnap-v1:');
      final s1 = computeDailySeed('2026-12-05');
      final s2 = computeDailySeed('2026-12-05');
      final s3 = computeDailySeed('2026-12-06');
      expect(s1, s2);
      expect(s1.toHex(), '235f0878625a50b2');
      expect(s1, isNot(s3));
      expect(s1.isNotZero, isTrue);
    });

    test('utcPlus7SeasonId rolls over Monday 00:00 WIB', () {
      // Sunday 2026-12-06 23:59 WIB == 2026-12-06 16:59 UTC
      final sunLate = DateTime.utc(2026, 12, 6, 16, 59);
      // Monday 2026-12-07 00:00 WIB == 2026-12-06 17:00 UTC
      final monStart = DateTime.utc(2026, 12, 6, 17, 0);
      expect(DailySeed.utcPlus7SeasonId(sunLate), '2026-W49');
      expect(DailySeed.utcPlus7SeasonId(monStart), '2026-W50');
    });
  });
}
