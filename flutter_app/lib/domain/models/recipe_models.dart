import '../../core/utils/kitchen_scaler.dart';

class CoreIngredientRequirement {
  final String ingredientId;
  final String nameTh;
  final double amountPerServing;
  final String unitTh;
  final bool isEssential;
  final bool scalable;
  final List<String> substitutes;

  const CoreIngredientRequirement({
    required this.ingredientId,
    required this.nameTh,
    required this.amountPerServing,
    required this.unitTh,
    required this.isEssential,
    required this.scalable,
    this.substitutes = const [],
  });
}

class PantryIngredientRequirement {
  final String pantryId;
  final String nameTh;
  final double amountPerServing;
  final String unitTh;
  final String visualMeasurementHintTh;

  const PantryIngredientRequirement({
    required this.pantryId,
    required this.nameTh,
    required this.amountPerServing,
    required this.unitTh,
    required this.visualMeasurementHintTh,
  });
}

class CookingStep {
  final int stepNumber;
  final String titleTh;
  final String instructionTh;
  final String visualCueTh;
  final int timerSeconds;
  final String warningTipTh;

  const CookingStep({
    required this.stepNumber,
    required this.titleTh,
    required this.instructionTh,
    required this.visualCueTh,
    required this.timerSeconds,
    required this.warningTipTh,
  });
}

class TasteFixer {
  final String problemTh;
  final String solutionTh;

  const TasteFixer({
    required this.problemTh,
    required this.solutionTh,
  });
}

class Recipe {
  final String id;
  final String nameTh;
  final String subtitleTh;
  final int prepTimeMinutes;
  final int cookTimeMinutes;
  final int baseServings;
  final bool isOnePan;
  final List<String> requiredEquipment;
  final NutritionPerServing nutritionPerServing;
  final List<CoreIngredientRequirement> coreIngredients;
  final List<PantryIngredientRequirement> pantryIngredients;
  final List<CookingStep> steps;
  final List<TasteFixer> tasteFixers;
  final List<String> leftoverChainRecipeIds;

  const Recipe({
    required this.id,
    required this.nameTh,
    required this.subtitleTh,
    required this.prepTimeMinutes,
    required this.cookTimeMinutes,
    required this.baseServings,
    required this.isOnePan,
    required this.requiredEquipment,
    required this.nutritionPerServing,
    required this.coreIngredients,
    required this.pantryIngredients,
    required this.steps,
    this.tasteFixers = const [],
    this.leftoverChainRecipeIds = const [],
  });
}
