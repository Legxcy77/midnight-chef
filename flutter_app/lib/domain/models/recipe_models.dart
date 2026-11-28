import '../../core/utils/kitchen_scaler.dart';

class FreshIngredientCatalogItem {
  final String id;
  final int yoloClassId;
  final String yoloLabel;
  final String nameTh;
  final String category;
  final String icon;

  const FreshIngredientCatalogItem({
    required this.id,
    required this.yoloClassId,
    required this.yoloLabel,
    required this.nameTh,
    required this.category,
    required this.icon,
  });

  factory FreshIngredientCatalogItem.fromJson(Map<String, dynamic> json) {
    return FreshIngredientCatalogItem(
      id: json['id'] as String,
      yoloClassId: (json['yolo_class_id'] as num).toInt(),
      yoloLabel: json['yolo_label'] as String,
      nameTh: json['name_th'] as String,
      category: json['category'] as String,
      icon: json['icon'] as String? ?? '🥘',
    );
  }
}

class PantryCatalogItem {
  final String id;
  final String nameTh;
  final bool defaultChecked;

  const PantryCatalogItem({
    required this.id,
    required this.nameTh,
    required this.defaultChecked,
  });

  factory PantryCatalogItem.fromJson(Map<String, dynamic> json) {
    return PantryCatalogItem(
      id: json['id'] as String,
      nameTh: json['name_th'] as String,
      defaultChecked: json['default_checked'] as bool? ?? false,
    );
  }
}

class EquipmentCatalogItem {
  final String id;
  final String nameTh;
  final String icon;

  const EquipmentCatalogItem({
    required this.id,
    required this.nameTh,
    required this.icon,
  });

  factory EquipmentCatalogItem.fromJson(Map<String, dynamic> json) {
    return EquipmentCatalogItem(
      id: json['id'] as String,
      nameTh: json['name_th'] as String,
      icon: json['icon'] as String? ?? '🍳',
    );
  }
}

class IngredientsCatalog {
  final List<FreshIngredientCatalogItem> freshIngredients;
  final List<PantryCatalogItem> pantryStaples;
  final List<EquipmentCatalogItem> equipmentCatalog;

  const IngredientsCatalog({
    required this.freshIngredients,
    required this.pantryStaples,
    required this.equipmentCatalog,
  });

  factory IngredientsCatalog.fromJson(Map<String, dynamic> json) {
    return IngredientsCatalog(
      freshIngredients: (json['fresh_ingredients'] as List<dynamic>)
          .map((e) => FreshIngredientCatalogItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      pantryStaples: (json['pantry_staples'] as List<dynamic>)
          .map((e) => PantryCatalogItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      equipmentCatalog: (json['equipment_catalog'] as List<dynamic>)
          .map((e) => EquipmentCatalogItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  FreshIngredientCatalogItem? findFreshById(String id) {
    for (final item in freshIngredients) {
      if (item.id == id) return item;
    }
    return null;
  }

  PantryCatalogItem? findPantryById(String id) {
    for (final item in pantryStaples) {
      if (item.id == id) return item;
    }
    return null;
  }

  EquipmentCatalogItem? findEquipmentById(String id) {
    for (final item in equipmentCatalog) {
      if (item.id == id) return item;
    }
    return null;
  }
}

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

  factory CoreIngredientRequirement.fromJson(Map<String, dynamic> json) {
    return CoreIngredientRequirement(
      ingredientId: json['ingredient_id'] as String,
      nameTh: json['name_th'] as String,
      amountPerServing: (json['amount_per_serving'] as num).toDouble(),
      unitTh: json['unit_th'] as String,
      isEssential: json['is_essential'] as bool? ?? true,
      scalable: json['scalable'] as bool? ?? true,
      substitutes: (json['substitutes'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
    );
  }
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

  factory PantryIngredientRequirement.fromJson(Map<String, dynamic> json) {
    return PantryIngredientRequirement(
      pantryId: json['pantry_id'] as String,
      nameTh: json['name_th'] as String,
      amountPerServing: (json['amount_per_serving'] as num).toDouble(),
      unitTh: json['unit_th'] as String,
      visualMeasurementHintTh: json['visual_measurement_hint_th'] as String? ?? '',
    );
  }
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

  factory CookingStep.fromJson(Map<String, dynamic> json) {
    return CookingStep(
      stepNumber: (json['step_number'] as num).toInt(),
      titleTh: json['title_th'] as String,
      instructionTh: json['instruction_th'] as String,
      visualCueTh: json['visual_cue_th'] as String,
      timerSeconds: (json['timer_seconds'] as num?)?.toInt() ?? 0,
      warningTipTh: json['warning_tip_th'] as String? ?? '',
    );
  }
}

class TasteFixer {
  final String problemTh;
  final String solutionTh;

  const TasteFixer({
    required this.problemTh,
    required this.solutionTh,
  });

  factory TasteFixer.fromJson(Map<String, dynamic> json) {
    return TasteFixer(
      problemTh: json['problem_th'] as String,
      solutionTh: json['solution_th'] as String,
    );
  }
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
  final List<String> tags;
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
    this.tags = const [],
    required this.nutritionPerServing,
    required this.coreIngredients,
    required this.pantryIngredients,
    required this.steps,
    this.tasteFixers = const [],
    this.leftoverChainRecipeIds = const [],
  });

  factory Recipe.fromJson(Map<String, dynamic> json) {
    final nut = json['nutrition_per_serving'] as Map<String, dynamic>;
    return Recipe(
      id: json['id'] as String,
      nameTh: json['name_th'] as String,
      subtitleTh: json['subtitle_th'] as String? ?? '',
      prepTimeMinutes: (json['prep_time_minutes'] as num).toInt(),
      cookTimeMinutes: (json['cook_time_minutes'] as num).toInt(),
      baseServings: (json['base_servings'] as num?)?.toInt() ?? 1,
      isOnePan: json['is_one_pan'] as bool? ?? false,
      requiredEquipment: (json['required_equipment'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
      tags: (json['tags'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
      nutritionPerServing: NutritionPerServing(
        caloriesKcal: (nut['calories_kcal'] as num).toInt(),
        proteinG: (nut['protein_g'] as num).toInt(),
        carbsG: (nut['carbs_g'] as num).toInt(),
        fatG: (nut['fat_g'] as num).toInt(),
      ),
      coreIngredients: (json['core_ingredients'] as List<dynamic>)
          .map((e) => CoreIngredientRequirement.fromJson(e as Map<String, dynamic>))
          .toList(),
      pantryIngredients: (json['pantry_ingredients'] as List<dynamic>)
          .map((e) => PantryIngredientRequirement.fromJson(e as Map<String, dynamic>))
          .toList(),
      steps: (json['steps'] as List<dynamic>)
          .map((e) => CookingStep.fromJson(e as Map<String, dynamic>))
          .toList(),
      tasteFixers: (json['taste_fixers'] as List<dynamic>? ?? const [])
          .map((e) => TasteFixer.fromJson(e as Map<String, dynamic>))
          .toList(),
      leftoverChainRecipeIds: (json['leftover_chain_recipe_ids'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
    );
  }
}
