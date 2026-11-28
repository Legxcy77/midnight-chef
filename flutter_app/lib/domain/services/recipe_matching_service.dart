import '../models/recipe_models.dart';

enum MatchTier {
  readyToCook,
  missingOne,
  notMatched,
}

class RecipeMatchResult {
  final Recipe recipe;
  final MatchTier tier;
  final double matchScore;
  final List<String> matchedIngredientIds;
  final List<String> missingEssentialIds;
  final List<String> missingPantryIds;
  final Map<String, String> usedSubstitutes;

  const RecipeMatchResult({
    required this.recipe,
    required this.tier,
    required this.matchScore,
    required this.matchedIngredientIds,
    required this.missingEssentialIds,
    required this.missingPantryIds,
    required this.usedSubstitutes,
  });
}

class RecipeMatchingService {
  static List<RecipeMatchResult> matchAndRankRecipes({
    required List<Recipe> allRecipes,
    required Set<String> userFreshIngredients,
    required Set<String> userPantryStaples,
    required Set<String> userEquipment,
    bool filterOnePanOnly = false,
  }) {
    final List<RecipeMatchResult> results = [];

    for (final recipe in allRecipes) {
      if (filterOnePanOnly && !recipe.isOnePan) continue;

      final bool hasRequiredEquipment = recipe.requiredEquipment.every(
        (eqId) => userEquipment.contains(eqId),
      );
      if (!hasRequiredEquipment) continue;

      final List<String> matched = [];
      final List<String> missingEssential = [];
      final Map<String, String> substitutesUsed = {};
      int optionalMatchedCount = 0;

      for (final coreIng in recipe.coreIngredients) {
        if (userFreshIngredients.contains(coreIng.ingredientId)) {
          matched.add(coreIng.ingredientId);
          if (!coreIng.isEssential) optionalMatchedCount++;
        } else {
          String? foundSub;
          for (final subId in coreIng.substitutes) {
            if (userFreshIngredients.contains(subId)) {
              foundSub = subId;
              break;
            }
          }

          if (foundSub != null) {
            matched.add(foundSub);
            substitutesUsed[coreIng.ingredientId] = foundSub;
          } else if (coreIng.isEssential) {
            missingEssential.add(coreIng.ingredientId);
          }
        }
      }

      final List<String> missingPantry = recipe.pantryIngredients
          .map((p) => p.pantryId)
          .where((pId) => !userPantryStaples.contains(pId))
          .toList();

      MatchTier tier;
      if (missingEssential.isEmpty) {
        tier = MatchTier.readyToCook;
      } else if (missingEssential.length == 1) {
        tier = MatchTier.missingOne;
      } else {
        tier = MatchTier.notMatched;
      }

      if (tier == MatchTier.notMatched) continue;

      double score = (tier == MatchTier.readyToCook) ? 100.0 : 60.0;
      score += (matched.length * 5.0);
      score += (optionalMatchedCount * 3.0);
      score -= (substitutesUsed.length * 3.0);
      score -= (missingPantry.length * 5.0);
      if (recipe.isOnePan) score += 4.0;
      if ((recipe.prepTimeMinutes + recipe.cookTimeMinutes) <= 10) score += 3.0;

      results.add(
        RecipeMatchResult(
          recipe: recipe,
          tier: tier,
          matchScore: score,
          matchedIngredientIds: matched,
          missingEssentialIds: missingEssential,
          missingPantryIds: missingPantry,
          usedSubstitutes: substitutesUsed,
        ),
      );
    }

    results.sort((a, b) => b.matchScore.compareTo(a.matchScore));
    return results;
  }
}

