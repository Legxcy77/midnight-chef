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

  /// คำนวณปริมาณตาม Rough Portion ของวัตถุดิบแต่ละชิ้น และปัดเศษเป็นหน่วย 0.5 ช้อนที่ตวงง่าย
  /// สำหรับเครื่องปรุง (isCondiment == true) จะปรับสเกลอย่างระมัดระวังและจำกัดช่วง [minAmount, maxAmount]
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
    final double servingRatio = targetServings / baseServings;
    final double portionFactor = isCondiment
        ? 1.0 + ((portion.factor - 1.0) * _condimentConservatism)
        : portion.factor;

    double rawScaled = baseAmount * servingRatio * portionFactor;

    if (isCondiment) {
      final double scaledMin = minAmount * servingRatio;
      final double scaledMax = maxAmount * servingRatio;
      rawScaled = rawScaled.clamp(scaledMin, scaledMax);
    }

    final double roundedHalf = (rawScaled * 2).round() / 2.0;
    final double finalValue = roundedHalf < 0.25 ? 0.25 : roundedHalf;
    return StructuredQuantity(value: finalValue, unitTh: unitTh);
  }

  static String formatQuantity(StructuredQuantity qty) {
    if (qty.value <= 0.25) {
      return 'ปลายช้อน (${qty.unitTh})';
    } else if (qty.value == 0.5) {
      return 'ครึ่ง ${qty.unitTh}';
    } else if (qty.value % 1 == 0) {
      return '${qty.value.toInt()} ${qty.unitTh}';
    } else {
      final int whole = qty.value.floor();
      return '$whole กับอีกครึ่ง ${qty.unitTh}';
    }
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
    final double factor = overallPortion.factor;
    return ScaledNutrition(
      totalCalories: (base.caloriesKcal * servings * factor).round(),
      totalProteinG: (base.proteinG * servings * factor).round(),
      totalCarbsG: (base.carbsG * servings * factor).round(),
      totalFatG: (base.fatG * servings * factor).round(),
    );
  }
}
