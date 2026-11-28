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
  /// แปลงปริมาณเครื่องปรุงตามจำนวนจาน และปัดเศษเป็นหน่วยครึ่งช้อนที่คนทำอาหารไม่เป็นตวงได้จริง
  static String formatKitchenAmount({
    required double baseAmount,
    required int targetServings,
    required int baseServings,
    required String unitTh,
  }) {
    final double rawScaled = (baseAmount / baseServings) * targetServings;
    final double roundedHalf = (rawScaled * 2).round() / 2.0;

    if (roundedHalf <= 0.25) {
      return 'ปลายช้อน ($unitTh)';
    } else if (roundedHalf == 0.5) {
      return 'ครึ่ง $unitTh';
    } else if (roundedHalf % 1 == 0) {
      return '${roundedHalf.toInt()} $unitTh';
    } else {
      final int whole = roundedHalf.floor();
      return '$whole กับอีกครึ่ง $unitTh';
    }
  }

  /// คำนวณแคลอรีและสารอาหารตามจำนวนจานที่เลือก
  static ScaledNutrition calculateScaledNutrition(
    NutritionPerServing base,
    int servings,
  ) {
    return ScaledNutrition(
      totalCalories: base.caloriesKcal * servings,
      totalProteinG: base.proteinG * servings,
      totalCarbsG: base.carbsG * servings,
      totalFatG: base.fatG * servings,
    );
  }
}

