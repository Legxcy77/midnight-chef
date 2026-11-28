enum RoughPortion {
  small(factor: 0.7, labelTh: 'น้อย'),
  normal(factor: 1.0, labelTh: 'พอดี 1 จาน'),
  large(factor: 1.4, labelTh: 'เยอะ');

  final double factor;
  final String labelTh;
  const RoughPortion({required this.factor, required this.labelTh});
}

class StructuredQuantity {
  final double value;
  final String unitTh;

  const StructuredQuantity({
    required this.value,
    required this.unitTh,
  });
}

class NutritionPerServing {
  final int caloriesKcal;
  final int proteinG;
  final int carbsG;
  final int fatG;

  const NutritionPerServing({
    required this.caloriesKcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });
}

class ScaledNutrition {
  final int totalCalories;
  final int totalProteinG;
  final int totalCarbsG;
  final int totalFatG;

  const ScaledNutrition({
    required this.totalCalories,
    required this.totalProteinG,
    required this.totalCarbsG,
    required this.totalFatG,
  });
}

class KitchenScaler {
  static const double _condimentConservatism = 0.75;

  /// คำนวณปริมาณตาม Rough Portion และจำนวนจาน (Serving Count) แยกกันอย่างชัดเจน:
  /// - วัตถุดิบหลัก: คูณด้วย portion.factor (0.7 / 1.0 / 1.4)
  /// - เครื่องปรุง (isCondiment == true): ลดความแรงของการสเกลด้วย _condimentConservatism (0.75)
  ///   และจำกัดช่วง [minAmount, maxAmount] ทั้งก่อนและหลังปัดเศษเพื่อไม่ให้เกินขีดจำกัด
  static StructuredQuantity scaleQuantity({
    required double baseAmount,
    required int targetServings,
    required int baseServings,
    required RoughPortion portion,
    required String unitTh,
    bool isCondiment = false,
    double minAmount = 0.25,
    double maxAmount = 4.0,
  }) {
    if (baseAmount.isNaN || baseAmount.isInfinite || baseAmount < 0) {
      throw ArgumentError.value(baseAmount, 'baseAmount', 'Must be a finite non-negative number');
    }
    if (targetServings <= 0) {
      throw ArgumentError.value(targetServings, 'targetServings', 'Must be >= 1');
    }
    if (baseServings <= 0) {
      throw ArgumentError.value(baseServings, 'baseServings', 'Must be >= 1');
    }
    if (minAmount.isNaN || maxAmount.isNaN || minAmount < 0 || minAmount > maxAmount) {
      throw ArgumentError('Invalid condiment bounds: minAmount ($minAmount) must be >= 0 and <= maxAmount ($maxAmount)');
    }

    if (baseAmount == 0) {
      return StructuredQuantity(value: 0.0, unitTh: unitTh);
    }

    final double servingRatio = targetServings / baseServings;
    final double portionFactor = isCondiment
        ? 1.0 + ((portion.factor - 1.0) * _condimentConservatism)
        : portion.factor;

    double rawScaled = baseAmount * servingRatio * portionFactor;

    final double scaledMin = minAmount * servingRatio;
    final double scaledMax = maxAmount * servingRatio;

    if (isCondiment) {
      rawScaled = rawScaled.clamp(scaledMin, scaledMax);
    }

    // ปัดเศษเป็นช่วงละ 0.5 (สำหรับค่าที่น้อยกว่า 0.375 แต่ > 0 ให้ใช้ 0.25)
    double rounded = (rawScaled * 2).round() / 2.0;
    if (rounded < 0.25) {
      rounded = 0.25;
    }

    // บังคับขอบเขตอีกครั้งหลังปัดเศษ เพื่อไม่ให้การปัดเศษดันค่าเกิน maxAmount หรือต่ำกว่า minAmount
    if (isCondiment) {
      if (rounded > scaledMax) {
        final double steppedDown = (scaledMax * 2).floor() / 2.0;
        rounded = steppedDown >= scaledMin ? steppedDown : scaledMax;
      } else if (rounded < scaledMin) {
        final double steppedUp = (scaledMin * 2).ceil() / 2.0;
        rounded = steppedUp <= scaledMax ? steppedUp : scaledMin;
      }
    }

    return StructuredQuantity(value: rounded, unitTh: unitTh);
  }

  static String formatQuantity(StructuredQuantity qty) {
    if (qty.value <= 0) {
      return '0 ${qty.unitTh}';
    }
    if (qty.value <= 0.25) {
      if (qty.unitTh.contains('ช้อน')) {
        return 'ปลายช้อน (${qty.unitTh})';
      }
      return '${qty.value} ${qty.unitTh}';
    }
    if (qty.value == 0.5) {
      return 'ครึ่ง ${qty.unitTh}';
    }
    if (qty.value % 1 == 0) {
      return '${qty.value.toInt()} ${qty.unitTh}';
    }
    if ((qty.value * 2) % 1 == 0) {
      final int whole = qty.value.floor();
      return '$whole กับอีกครึ่ง ${qty.unitTh}';
    }
    return '${qty.value} ${qty.unitTh}';
  }

  static String formatKitchenAmount({
    required double baseAmount,
    required int targetServings,
    required int baseServings,
    required String unitTh,
    RoughPortion portion = RoughPortion.normal,
    bool isCondiment = false,
    double minAmount = 0.25,
    double maxAmount = 4.0,
  }) {
    final qty = scaleQuantity(
      baseAmount: baseAmount,
      targetServings: targetServings,
      baseServings: baseServings,
      portion: portion,
      unitTh: unitTh,
      isCondiment: isCondiment,
      minAmount: minAmount,
      maxAmount: maxAmount,
    );
    return formatQuantity(qty);
  }

  static ScaledNutrition calculateScaledNutrition(
    NutritionPerServing base,
    int servings, {
    RoughPortion overallPortion = RoughPortion.normal,
  }) {
    if (servings <= 0) {
      throw ArgumentError.value(servings, 'servings', 'Must be >= 1');
    }
    final double factor = overallPortion.factor;
    return ScaledNutrition(
      totalCalories: (base.caloriesKcal * servings * factor).round(),
      totalProteinG: (base.proteinG * servings * factor).round(),
      totalCarbsG: (base.carbsG * servings * factor).round(),
      totalFatG: (base.fatG * servings * factor).round(),
    );
  }
}
