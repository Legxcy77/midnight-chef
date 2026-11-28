import 'package:flutter_test/flutter_test.dart';
import 'package:midnight_chef/core/utils/kitchen_scaler.dart';

void main() {
  group('KitchenScaler — Portion & Dampening Semantics', () {
    test('scales primary ingredients by small (0.7), normal (1.0), large (1.4)', () {
      expect(
        KitchenScaler.scaleQuantity(
          baseAmount: 5.0,
          targetServings: 1,
          baseServings: 1,
          portion: RoughPortion.small,
          unitTh: 'ช้อนกินข้าว',
        ).value,
        3.5,
      );
      expect(
        KitchenScaler.scaleQuantity(
          baseAmount: 5.0,
          targetServings: 1,
          baseServings: 1,
          portion: RoughPortion.normal,
          unitTh: 'ช้อนกินข้าว',
        ).value,
        5.0,
      );
      expect(
        KitchenScaler.scaleQuantity(
          baseAmount: 5.0,
          targetServings: 1,
          baseServings: 1,
          portion: RoughPortion.large,
          unitTh: 'ช้อนกินข้าว',
        ).value,
        7.0,
      );
    });

    test('dampens condiment scaling conservatively (0.75) vs primary ingredients', () {
      // base 2.0 * large condiment factor (1 + 0.4 * 0.75 = 1.3) = 2.6 -> rounds to 2.5
      final condiment = KitchenScaler.scaleQuantity(
        baseAmount: 2.0,
        targetServings: 1,
        baseServings: 1,
        portion: RoughPortion.large,
        unitTh: 'ช้อนกินข้าว',
        isCondiment: true,
        minAmount: 0.5,
        maxAmount: 4.0,
      );
      // base 2.0 * large primary factor (1.4) = 2.8 -> rounds to 3.0
      final primary = KitchenScaler.scaleQuantity(
        baseAmount: 2.0,
        targetServings: 1,
        baseServings: 1,
        portion: RoughPortion.large,
        unitTh: 'ช้อนกินข้าว',
        isCondiment: false,
      );
      expect(condiment.value, 2.5);
      expect(primary.value, 3.0);
    });
  });

  group('KitchenScaler — Clamping, Rounding & Edge Cases', () {
    test('never exceeds maxAmount after rounding', () {
      // 2.0 * 1.3 = 2.6 -> clamped to 2.3 -> must NOT round up to 2.5 (> 2.3)
      final res = KitchenScaler.scaleQuantity(
        baseAmount: 2.0,
        targetServings: 1,
        baseServings: 1,
        portion: RoughPortion.large,
        unitTh: 'ช้อนกินข้าว',
        isCondiment: true,
        minAmount: 0.5,
        maxAmount: 2.3,
      );
      expect(res.value, lessThanOrEqualTo(2.3));
      expect(res.value, 2.0);
    });

    test('returns 0 for zero baseAmount instead of clamping up to 0.25', () {
      final res = KitchenScaler.scaleQuantity(
        baseAmount: 0.0,
        targetServings: 2,
        baseServings: 1,
        portion: RoughPortion.normal,
        unitTh: 'ช้อนชา',
        isCondiment: true,
      );
      expect(res.value, 0.0);
      expect(KitchenScaler.formatQuantity(res), '0 ช้อนชา');
    });

    test('handles very small and very large quantities predictably', () {
      final tiny = KitchenScaler.scaleQuantity(
        baseAmount: 0.01,
        targetServings: 1,
        baseServings: 1,
        portion: RoughPortion.small,
        unitTh: 'ช้อนชา',
      );
      expect(tiny.value, 0.25);

      final hugePrimary = KitchenScaler.scaleQuantity(
        baseAmount: 100.0,
        targetServings: 1,
        baseServings: 1,
        portion: RoughPortion.large,
        unitTh: 'กรัม',
      );
      expect(hugePrimary.value, 140.0);
    });

    test('throws ArgumentError on negative, NaN, zero servings, or invalid bounds', () {
      expect(
        () => KitchenScaler.scaleQuantity(
          baseAmount: -1.0,
          targetServings: 1,
          baseServings: 1,
          portion: RoughPortion.normal,
          unitTh: 'ช้อนชา',
        ),
        throwsArgumentError,
      );
      expect(
        () => KitchenScaler.scaleQuantity(
          baseAmount: 1.0,
          targetServings: 0,
          baseServings: 1,
          portion: RoughPortion.normal,
          unitTh: 'ช้อนชา',
        ),
        throwsArgumentError,
      );
      expect(
        () => KitchenScaler.scaleQuantity(
          baseAmount: 1.0,
          targetServings: 1,
          baseServings: 0,
          portion: RoughPortion.normal,
          unitTh: 'ช้อนชา',
        ),
        throwsArgumentError,
      );
      expect(
        () => KitchenScaler.scaleQuantity(
          baseAmount: 1.0,
          targetServings: 1,
          baseServings: 1,
          portion: RoughPortion.normal,
          unitTh: 'ช้อนชา',
          isCondiment: true,
          minAmount: 3.0,
          maxAmount: 1.0,
        ),
        throwsArgumentError,
      );
    });

    test('formats non-spoon and unsupported units without spoon idioms', () {
      expect(
        KitchenScaler.formatQuantity(
          const StructuredQuantity(value: 0.25, unitTh: 'ถ้วย'),
        ),
        '0.25 ถ้วย',
      );
      expect(
        KitchenScaler.formatQuantity(
          const StructuredQuantity(value: 0.25, unitTh: 'ช้อนชา'),
        ),
        'ปลายช้อน (ช้อนชา)',
      );
      expect(
        KitchenScaler.formatQuantity(
          const StructuredQuantity(value: 1.5, unitTh: 'ฟอง'),
        ),
        '1 กับอีกครึ่ง ฟอง',
      );
    });
  });
}

