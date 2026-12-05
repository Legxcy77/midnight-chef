import '../../core/utils/kitchen_scaler.dart';

enum PreparationState {
  raw('ดิบ/สด'),
  processed('แปรรูป'),
  canned('กระป๋อง'),
  marinated('หมักปรุงรส'),
  other('อื่นๆ');

  final String labelTh;
  const PreparationState(this.labelTh);

  static PreparationState fromString(String? value) {
    for (final state in PreparationState.values) {
      if (state.name == value) return state;
    }
    return PreparationState.raw;
  }
}

enum IngredientSource {
  detected,
  quickTap,
  manualSearch;

  static IngredientSource fromString(String? value) {
    for (final src in IngredientSource.values) {
      if (src.name == value) return src;
    }
    return IngredientSource.quickTap;
  }
}

/// ผลลัพธ์ดิบจากโมเดล YOLO (ห้ามส่งเข้า Recipe Matching Engine โดยตรง ต้องผ่านการยืนยันจากผู้ใช้ก่อน)
class DetectedIngredient {
  final int yoloClassId;
  final String yoloLabel;
  final double confidence;
  final int? secondBestClassId;
  final bool isFoodSafetyVerified; // Always false for vision detections

  const DetectedIngredient({
    required this.yoloClassId,
    required this.yoloLabel,
    required this.confidence,
    this.secondBestClassId,
    this.isFoodSafetyVerified = false,
  });
}

/// วัตถุดิบในครัวที่ผ่านการ Normalize เป็น Canonical ID และยืนยันโดยผู้ใช้แล้วเท่านั้น
class KitchenIngredient {
  final String canonicalId;
  final String nameTh;
  final bool userConfirmed;
  final PreparationState preparationState;
  final RoughPortion portion;
  final List<String> allergens;
  final bool allergenVerified;
  final IngredientSource source;

  const KitchenIngredient({
    required this.canonicalId,
    required this.nameTh,
    required this.userConfirmed,
    this.preparationState = PreparationState.raw,
    this.portion = RoughPortion.normal,
    this.allergens = const [],
    this.allergenVerified = true,
    this.source = IngredientSource.quickTap,
  });

  KitchenIngredient copyWith({
    bool? userConfirmed,
    PreparationState? preparationState,
    RoughPortion? portion,
  }) {
    return KitchenIngredient(
      canonicalId: canonicalId,
      nameTh: nameTh,
      userConfirmed: userConfirmed ?? this.userConfirmed,
      preparationState: preparationState ?? this.preparationState,
      portion: portion ?? this.portion,
      allergens: allergens,
      allergenVerified: allergenVerified,
      source: source,
    );
  }

  Map<String, dynamic> toJson() => {
        'canonical_id': canonicalId,
        'name_th': nameTh,
        'user_confirmed': userConfirmed,
        'preparation_state': preparationState.name,
        'portion': portion.name,
        'allergens': allergens,
        'allergen_verified': allergenVerified,
        'source': source.name,
      };

  factory KitchenIngredient.fromJson(Map<String, dynamic> json) {
    final portionName = json['portion'] as String?;
    final parsedPortion = RoughPortion.values.firstWhere(
      (p) => p.name == portionName,
      orElse: () => RoughPortion.normal,
    );
    return KitchenIngredient(
      canonicalId: json['canonical_id'] as String,
      nameTh: json['name_th'] as String,
      userConfirmed: json['user_confirmed'] as bool? ?? false,
      preparationState:
          PreparationState.fromString(json['preparation_state'] as String?),
      portion: parsedPortion,
      allergens: (json['allergens'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
      allergenVerified: json['allergen_verified'] as bool? ?? false,
      source: IngredientSource.fromString(json['source'] as String?),
    );
  }
}

class UserKitchenProfile {
  final List<KitchenIngredient> ingredients;
  final Set<String> pantryIds;
  final Set<String> equipmentIds;
  final Set<String> dietaryRestrictions;
  final bool safetyDisclaimerAccepted;
  final bool hasCompletedKitchenSetup;
  final String voicePersona;

  const UserKitchenProfile({
    this.ingredients = const [],
    required this.pantryIds,
    required this.equipmentIds,
    this.dietaryRestrictions = const {},
    this.safetyDisclaimerAccepted = true,
    this.hasCompletedKitchenSetup = false,
    this.voicePersona = 'buddy',
  });

  UserKitchenProfile copyWith({
    List<KitchenIngredient>? ingredients,
    Set<String>? pantryIds,
    Set<String>? equipmentIds,
    Set<String>? dietaryRestrictions,
    bool? safetyDisclaimerAccepted,
    bool? hasCompletedKitchenSetup,
    String? voicePersona,
  }) {
    return UserKitchenProfile(
      ingredients: ingredients ?? this.ingredients,
      pantryIds: pantryIds ?? this.pantryIds,
      equipmentIds: equipmentIds ?? this.equipmentIds,
      dietaryRestrictions: dietaryRestrictions ?? this.dietaryRestrictions,
      safetyDisclaimerAccepted:
          safetyDisclaimerAccepted ?? this.safetyDisclaimerAccepted,
      hasCompletedKitchenSetup:
          hasCompletedKitchenSetup ?? this.hasCompletedKitchenSetup,
      voicePersona: voicePersona ?? this.voicePersona,
    );
  }

  Map<String, dynamic> toJson() => {
        'ingredients': ingredients.map((e) => e.toJson()).toList(),
        'pantry_ids': pantryIds.toList(),
        'equipment_ids': equipmentIds.toList(),
        'dietary_restrictions': dietaryRestrictions.toList(),
        'safety_disclaimer_accepted': safetyDisclaimerAccepted,
        'has_completed_kitchen_setup': hasCompletedKitchenSetup,
        'voice_persona': voicePersona,
      };

  factory UserKitchenProfile.fromJson(Map<String, dynamic> json) {
    return UserKitchenProfile(
      ingredients: (json['ingredients'] as List<dynamic>? ?? const [])
          .map((e) => KitchenIngredient.fromJson(e as Map<String, dynamic>))
          .toList(),
      pantryIds: (json['pantry_ids'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toSet(),
      equipmentIds: (json['equipment_ids'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toSet(),
      dietaryRestrictions:
          (json['dietary_restrictions'] as List<dynamic>? ?? const [])
              .map((e) => e as String)
              .toSet(),
      safetyDisclaimerAccepted:
          json['safety_disclaimer_accepted'] as bool? ?? true,
      hasCompletedKitchenSetup:
          json['has_completed_kitchen_setup'] as bool? ?? false,
      voicePersona: json['voice_persona'] as String? ?? 'buddy',
    );
  }

  static const String kSafetyDisclaimerTh =
      'ข้อควรระวัง: แอปพลิเคชันนี้เป็นเพียงผู้ช่วยแนะนำสูตรอาหารเบื้องต้น ไม่สามารถรับรองความปลอดสารก่อภูมิแพ้ 100% หรือป้องกันการปนเปื้อนข้าม (Cross-Contamination) ได้ กรุณาตรวจสอบฉลากเครื่องปรุงจริงทุกครั้ง';
}

class FreshIngredientCatalogItem {
  final String id;
  final int yoloClassId;
  final String yoloLabel;
  final String nameTh;
  final List<String> aliases;
  final String category;
  final String icon;
  final List<String> allergens;
  final bool allergenVerified;
  final List<PreparationState> supportedPrepStates;

  const FreshIngredientCatalogItem({
    required this.id,
    required this.yoloClassId,
    required this.yoloLabel,
    required this.nameTh,
    this.aliases = const [],
    required this.category,
    required this.icon,
    this.allergens = const [],
    this.allergenVerified = true,
    this.supportedPrepStates = const [PreparationState.raw],
  });

  factory FreshIngredientCatalogItem.fromJson(Map<String, dynamic> json) {
    final rawStates =
        (json['supported_prep_states'] as List<dynamic>? ?? const ['raw'])
            .map((e) => PreparationState.fromString(e as String?))
            .toList();
    return FreshIngredientCatalogItem(
      id: json['id'] as String,
      yoloClassId: (json['yolo_class_id'] as num).toInt(),
      yoloLabel: json['yolo_label'] as String,
      nameTh: json['name_th'] as String,
      aliases: (json['aliases'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
      category: json['category'] as String,
      icon: json['icon'] as String? ?? '🥘',
      allergens: (json['allergens'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
      allergenVerified: json['allergen_verified'] as bool? ?? false,
      supportedPrepStates:
          rawStates.isEmpty ? const [PreparationState.raw] : rawStates,
    );
  }
}

class PantryCatalogItem {
  final String id;
  final String nameTh;
  final bool defaultChecked;
  final List<String> allergens;
  final bool allergenVerified;

  const PantryCatalogItem({
    required this.id,
    required this.nameTh,
    required this.defaultChecked,
    this.allergens = const [],
    this.allergenVerified = true,
  });

  factory PantryCatalogItem.fromJson(Map<String, dynamic> json) {
    return PantryCatalogItem(
      id: json['id'] as String,
      nameTh: json['name_th'] as String,
      defaultChecked: json['default_checked'] as bool? ?? false,
      allergens: (json['allergens'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
      allergenVerified: json['allergen_verified'] as bool? ?? false,
    );
  }
}

class EquipmentCatalogItem {
  final String id;
  final String nameTh;
  final String icon;
  final List<String> capabilities;

  const EquipmentCatalogItem({
    required this.id,
    required this.nameTh,
    required this.icon,
    this.capabilities = const [],
  });

  factory EquipmentCatalogItem.fromJson(Map<String, dynamic> json) {
    return EquipmentCatalogItem(
      id: json['id'] as String,
      nameTh: json['name_th'] as String,
      icon: json['icon'] as String? ?? '🍳',
      capabilities: (json['capabilities'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
    );
  }
}

class DietaryRestrictionItem {
  final String id;
  final String nameTh;
  final String icon;

  const DietaryRestrictionItem({
    required this.id,
    required this.nameTh,
    required this.icon,
  });

  factory DietaryRestrictionItem.fromJson(Map<String, dynamic> json) {
    return DietaryRestrictionItem(
      id: json['id'] as String,
      nameTh: json['name_th'] as String,
      icon: json['icon'] as String? ?? '🚫',
    );
  }
}

class IngredientsCatalog {
  final List<FreshIngredientCatalogItem> freshIngredients;
  final List<PantryCatalogItem> pantryStaples;
  final List<EquipmentCatalogItem> equipmentCatalog;
  final List<DietaryRestrictionItem> dietaryBlacklistCatalog;

  const IngredientsCatalog({
    required this.freshIngredients,
    required this.pantryStaples,
    required this.equipmentCatalog,
    this.dietaryBlacklistCatalog = const [],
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
      dietaryBlacklistCatalog:
          (json['dietary_blacklist_catalog'] as List<dynamic>? ?? const [])
              .map((e) => DietaryRestrictionItem.fromJson(e as Map<String, dynamic>))
              .toList(),
    );
  }

  FreshIngredientCatalogItem? findFreshById(String id) {
    for (final item in freshIngredients) {
      if (item.id == id) return item;
    }
    return null;
  }

  FreshIngredientCatalogItem? findFreshByYoloClassId(int classId) {
    for (final item in freshIngredients) {
      if (item.yoloClassId == classId) return item;
    }
    return null;
  }

  /// Canonicalize an ingredient reference by ID, YOLO label, Thai name, or alias.
  FreshIngredientCatalogItem? resolveFreshByQuery(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    for (final item in freshIngredients) {
      if (item.id.toLowerCase() == normalized ||
          item.yoloLabel.toLowerCase() == normalized ||
          item.nameTh.toLowerCase() == normalized ||
          item.aliases.any((a) => a.toLowerCase() == normalized)) {
        return item;
      }
    }
    return null;
  }

  /// Offline canonical search supporting Thai names, English YOLO labels, aliases, and canonical IDs.
  /// Exact matches are ranked before substring matches, with no duplicate canonical items.
  List<FreshIngredientCatalogItem> searchFreshIngredients(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      return List<FreshIngredientCatalogItem>.unmodifiable(freshIngredients);
    }

    final List<FreshIngredientCatalogItem> exactMatches = [];
    final List<FreshIngredientCatalogItem> partialMatches = [];

    for (final item in freshIngredients) {
      final idLower = item.id.toLowerCase();
      final labelLower = item.yoloLabel.toLowerCase();
      final nameLower = item.nameTh.toLowerCase();
      final aliasLowers = item.aliases.map((a) => a.toLowerCase()).toList();

      final bool isExact = idLower == normalized ||
          labelLower == normalized ||
          nameLower == normalized ||
          aliasLowers.contains(normalized);

      if (isExact) {
        exactMatches.add(item);
        continue;
      }

      final bool isPartial = idLower.contains(normalized) ||
          labelLower.contains(normalized) ||
          nameLower.contains(normalized) ||
          aliasLowers.any((a) => a.contains(normalized));

      if (isPartial) {
        partialMatches.add(item);
      }
    }

    return [...exactMatches, ...partialMatches];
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

  Set<String> capabilitiesForEquipment(Set<String> equipmentIds) {
    final Set<String> caps = {};
    for (final eqId in equipmentIds) {
      final eq = findEquipmentById(eqId);
      if (eq != null) caps.addAll(eq.capabilities);
    }
    return caps;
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
  final bool isCondiment;
  final double minAmount;
  final double maxAmount;
  final String visualMeasurementHintTh;

  const PantryIngredientRequirement({
    required this.pantryId,
    required this.nameTh,
    required this.amountPerServing,
    required this.unitTh,
    this.isCondiment = true,
    this.minAmount = 0.25,
    this.maxAmount = 4.0,
    required this.visualMeasurementHintTh,
  });

  factory PantryIngredientRequirement.fromJson(Map<String, dynamic> json) {
    return PantryIngredientRequirement(
      pantryId: json['pantry_id'] as String,
      nameTh: json['name_th'] as String,
      amountPerServing: (json['amount_per_serving'] as num).toDouble(),
      unitTh: json['unit_th'] as String,
      isCondiment: json['is_condiment'] as bool? ?? true,
      minAmount: (json['min_amount'] as num?)?.toDouble() ?? 0.25,
      maxAmount: (json['max_amount'] as num?)?.toDouble() ?? 4.0,
      visualMeasurementHintTh: json['visual_measurement_hint_th'] as String? ?? '',
    );
  }
}

class HeatControl {
  final String type; // qualitative_stove | celsius_timer | watt_timer
  final String level;
  final int? celsius;
  final int? watts;
  final String guidanceTh;

  const HeatControl({
    required this.type,
    required this.level,
    this.celsius,
    this.watts,
    required this.guidanceTh,
  });

  factory HeatControl.fromJson(Map<String, dynamic> json) {
    return HeatControl(
      type: json['type'] as String,
      level: json['level'] as String? ?? 'medium',
      celsius: (json['celsius'] as num?)?.toInt(),
      watts: (json['watts'] as num?)?.toInt(),
      guidanceTh: json['guidance_th'] as String? ?? '',
    );
  }
}

class CookingStep {
  final int stepNumber;
  final String phase; // prep | cook
  final String titleTh;
  final String instructionTh;
  final String? equipmentId;
  final HeatControl? heatControl;
  final String visualCueTh;
  final String completionConditionTh;
  final int? timerSeconds; // Optional per step
  final String warningTipTh;
  final String? voiceScriptTh;
  final String? voiceScriptProTh;

  const CookingStep({
    required this.stepNumber,
    this.phase = 'cook',
    required this.titleTh,
    required this.instructionTh,
    this.equipmentId,
    this.heatControl,
    required this.visualCueTh,
    this.completionConditionTh = '',
    this.timerSeconds,
    this.warningTipTh = '',
    this.voiceScriptTh,
    this.voiceScriptProTh,
  });

  bool get isPrepPhase => phase == 'prep';

  String speechTextForPersona(String persona) {
    if (persona == 'pro' &&
        voiceScriptProTh != null &&
        voiceScriptProTh!.trim().isNotEmpty) {
      return voiceScriptProTh!.trim();
    }
    if (voiceScriptTh != null && voiceScriptTh!.trim().isNotEmpty) {
      return voiceScriptTh!.trim();
    }
    return instructionTh;
  }

  factory CookingStep.fromJson(Map<String, dynamic> json) {
    return CookingStep(
      stepNumber: (json['step_number'] as num).toInt(),
      phase: json['phase'] as String? ?? 'cook',
      titleTh: json['title_th'] as String,
      instructionTh: json['instruction_th'] as String,
      equipmentId: json['equipment_id'] as String?,
      heatControl: json['heat_control'] != null
          ? HeatControl.fromJson(json['heat_control'] as Map<String, dynamic>)
          : null,
      visualCueTh: json['visual_cue_th'] as String,
      completionConditionTh: json['completion_condition_th'] as String? ?? '',
      timerSeconds: (json['timer_seconds'] as num?)?.toInt(),
      warningTipTh: json['warning_tip_th'] as String? ?? '',
      voiceScriptTh: json['voice_script_th'] as String?,
      voiceScriptProTh: json['voice_script_pro_th'] as String?,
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
  final bool isSoloSurvival;
  final List<String> requiredEquipment;
  final List<String> requiredCapabilities;
  final List<String> tags;
  final List<String> leftoverTags;
  final List<String> allergens;
  final bool allergenVerified;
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
    this.isSoloSurvival = false,
    required this.requiredEquipment,
    this.requiredCapabilities = const [],
    this.tags = const [],
    this.leftoverTags = const [],
    this.allergens = const [],
    this.allergenVerified = false,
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
      isSoloSurvival: json['is_solo_survival'] as bool? ?? false,
      requiredEquipment: (json['required_equipment'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
      requiredCapabilities:
          (json['required_capabilities'] as List<dynamic>? ?? const [])
              .map((e) => e as String)
              .toList(),
      tags: (json['tags'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
      leftoverTags: (json['leftover_tags'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
      allergens: (json['allergens'] as List<dynamic>? ?? const [])
          .map((e) => e as String)
          .toList(),
      allergenVerified: json['allergen_verified'] as bool? ?? false,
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
      leftoverChainRecipeIds:
          (json['leftover_chain_recipe_ids'] as List<dynamic>? ?? const [])
              .map((e) => e as String)
              .toList(),
    );
  }
}
