import '../models/recipe_models.dart';

enum MatchTier {
  readyToCook,
  missingOne,
  excludedByTier1,
  notMatched,
}

class RecipeMatch {
  final Recipe recipe;
  final MatchTier tier;
  final bool isSoloSurvival;
  final double matchScore;
  final List<String> matchedIngredientIds;
  final List<String> missingEssentialIds;
  final List<String> missingPantryIds;
  final Map<String, String> usedSubstitutes;
  final List<String> safetyWarnings;

  const RecipeMatch({
    required this.recipe,
    required this.tier,
    required this.isSoloSurvival,
    required this.matchScore,
    required this.matchedIngredientIds,
    required this.missingEssentialIds,
    required this.missingPantryIds,
    required this.usedSubstitutes,
    this.safetyWarnings = const [],
  });
}

class RecipeMatchingService {
  /// 3-Tier Rule-Based Recipe Matching Engine:
  /// - รับเฉพาะ KitchenIngredient ที่ userConfirmed == true เท่านั้น
  /// - Tier 1 (Hard Filter): ตัดเมนูที่ขัดกับ Dietary Restrictions (รวมถึงเครื่องปรุงและตัวทดแทน) หรือไม่มีอุปกรณ์/Capabilities
  /// - Tier 2 (Ready 100% & Solo Survival): วัตถุดิบหลักครบทุกตัว
  /// - Tier 3 (Missing Only 1 Item): ขาดวัตถุดิบหลักไม่ซ้ำกันเพียง 1 อย่าง (ไม่นับ Optional / Pantry)
  static List<RecipeMatch> matchAndRankRecipes({
    required List<Recipe> allRecipes,
    required List<KitchenIngredient> userIngredients,
    required UserKitchenProfile kitchenProfile,
    required IngredientsCatalog catalog,
    bool filterOnePanOnly = false,
    String? filterLeftoverTag,
  }) {
    // 1. Normalize: รับเฉพาะวัตถุดิบที่ผู้ใช้ยืนยันแล้วเท่านั้น
    final Map<String, KitchenIngredient> confirmedMap = {
      for (final ing in userIngredients)
        if (ing.userConfirmed) ing.canonicalId: ing,
    };
    final Set<String> availableCapabilities =
        catalog.capabilitiesForEquipment(kitchenProfile.equipmentIds);

    final List<RecipeMatch> results = [];

    for (final recipe in allRecipes) {
      if (filterOnePanOnly && !recipe.isOnePan) continue;
      if (filterLeftoverTag != null &&
          !recipe.leftoverTags.contains(filterLeftoverTag)) {
        continue;
      }

      // =====================================================================
      // TIER 1: HARD FILTER (Dietary Safety + Allergen + Equipment + Capabilities)
      // =====================================================================
      if (_violatesTier1DietarySafety(recipe, kitchenProfile, catalog)) {
        continue;
      }

      final bool hasEquipment = recipe.requiredEquipment.every(
        (eqId) => kitchenProfile.equipmentIds.contains(eqId),
      );
      final bool hasCapabilities = recipe.requiredCapabilities.every(
        (cap) => availableCapabilities.contains(cap),
      );
      if (!hasEquipment || !hasCapabilities) {
        continue;
      }

      // =====================================================================
      // TIER 2 & TIER 3: INGREDIENT MATCHING (Deduplicated Unique Requirements)
      // =====================================================================
      final Set<String> matchedSet = {};
      final Set<String> essentialIngredientIds = {};
      final Set<String> missingEssentialSet = {}; // Deduplicate repeated references
      final Map<String, String> substitutesUsed = {};
      int optionalMatchedCount = 0;

      for (final coreIng in recipe.coreIngredients) {
        if (coreIng.isEssential) {
          essentialIngredientIds.add(coreIng.ingredientId);
        }

        if (confirmedMap.containsKey(coreIng.ingredientId)) {
          matchedSet.add(coreIng.ingredientId);
          if (!coreIng.isEssential) optionalMatchedCount++;
        } else {
          // ตรวจหาวัตถุดิบทดแทนที่ปลอดภัยต่อ Dietary Restrictions เท่านั้น
          final String? safeSub = _findSafeSubstitute(
            candidateSubstitutes: coreIng.substitutes,
            confirmedMap: confirmedMap,
            restrictions: kitchenProfile.dietaryRestrictions,
            catalog: catalog,
          );

          if (safeSub != null) {
            matchedSet.add(safeSub);
            substitutesUsed[coreIng.ingredientId] = safeSub;
          } else if (coreIng.isEssential) {
            missingEssentialSet.add(coreIng.ingredientId);
          }
        }
      }

      final List<String> missingPantry = recipe.pantryIngredients
          .map((p) => p.pantryId)
          .where((pId) => !kitchenProfile.pantryIds.contains(pId))
          .toList();

      MatchTier tier;
      if (missingEssentialSet.isEmpty) {
        tier = MatchTier.readyToCook;
      } else if (missingEssentialSet.length == 1) {
        tier = MatchTier.missingOne;
      } else {
        tier = MatchTier.notMatched;
      }

      if (tier == MatchTier.notMatched) continue;

      final bool isSoloSurvival = recipe.isSoloSurvival ||
          (tier == MatchTier.readyToCook && essentialIngredientIds.length == 1);

      final List<String> safetyWarnings = [];
      if (!recipe.allergenVerified) {
        safetyWarnings.add('ส่วนผสมบางรายการยังไม่ยืนยันสารก่อภูมิแพ้ครบถ้วน');
      }

      double score = (tier == MatchTier.readyToCook) ? 100.0 : 60.0;
      if (isSoloSurvival) score += 5.0;
      score += (matchedSet.length * 5.0);
      score += (optionalMatchedCount * 3.0);
      score -= (substitutesUsed.length * 3.0);
      score -= (missingPantry.length * 5.0);
      if (recipe.isOnePan) score += 4.0;
      if ((recipe.prepTimeMinutes + recipe.cookTimeMinutes) <= 10) score += 3.0;

      results.add(
        RecipeMatch(
          recipe: recipe,
          tier: tier,
          isSoloSurvival: isSoloSurvival,
          matchScore: score,
          matchedIngredientIds: matchedSet.toList(),
          missingEssentialIds: missingEssentialSet.toList(),
          missingPantryIds: missingPantry,
          usedSubstitutes: substitutesUsed,
          safetyWarnings: safetyWarnings,
        ),
      );
    }

    results.sort((a, b) => b.matchScore.compareTo(a.matchScore));
    return results;
  }

  static bool _violatesTier1DietarySafety(
    Recipe recipe,
    UserKitchenProfile profile,
    IngredientsCatalog catalog,
  ) {
    final restrictions = profile.dietaryRestrictions;
    if (restrictions.isEmpty) return false;

    // 1. ตรวจ Allergen ระดับสูตรอาหาร และสถานะการยืนยันสารก่อภูมิแพ้
    if (!recipe.allergenVerified) {
      return true;
    }
    if (recipe.allergens.any((a) => restrictions.contains(a))) {
      return true;
    }

    // 2. ตรวจวัตถุดิบหลักทุกตัวในสูตร (หากไม่พบใน Catalog ให้ถือว่าไม่ปลอดภัยไว้ก่อน)
    for (final core in recipe.coreIngredients) {
      final item = catalog.findFreshById(core.ingredientId);
      if (item == null) return true;
      if (item.allergens.any((a) => restrictions.contains(a))) return true;
      if (!item.allergenVerified) return true;
    }

    // 3. ตรวจเครื่องปรุงและซอสทั้งหมดในสูตร (เช่น น้ำปลา / ซอสหอยนางรม -> contains_seafood)
    for (final pantry in recipe.pantryIngredients) {
      final pItem = catalog.findPantryById(pantry.pantryId);
      if (pItem == null) return true;
      if (pItem.allergens.any((a) => restrictions.contains(a))) return true;
      if (!pItem.allergenVerified) return true;
    }

    return false;
  }

  static String? _findSafeSubstitute({
    required List<String> candidateSubstitutes,
    required Map<String, KitchenIngredient> confirmedMap,
    required Set<String> restrictions,
    required IngredientsCatalog catalog,
  }) {
    for (final subId in candidateSubstitutes) {
      if (!confirmedMap.containsKey(subId)) continue;
      final subCatalog = catalog.findFreshById(subId);
      if (subCatalog == null) continue;

      final bool violates =
          subCatalog.allergens.any((a) => restrictions.contains(a));
      final bool unverified =
          !subCatalog.allergenVerified && restrictions.isNotEmpty;

      if (!violates && !unverified) {
        return subId;
      }
    }
    return null;
  }
}
