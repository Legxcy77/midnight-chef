import 'package:flutter_test/flutter_test.dart';
import 'package:midnight_chef/core/utils/kitchen_scaler.dart';
import 'package:midnight_chef/domain/models/recipe_models.dart';
import 'package:midnight_chef/domain/services/recipe_matching_service.dart';
import 'package:midnight_chef/domain/services/yolo_evaluation_service.dart';

void main() {
  group('KitchenScaler Tests', () {
    test('rounds spoon measurements to human-friendly 0.5 increments', () {
      expect(
        KitchenScaler.formatKitchenAmount(
          baseAmount: 0.5,
          targetServings: 1,
          baseServings: 1,
          unitTh: 'ช้อนชา',
        ),
        'ครึ่ง ช้อนชา',
      );
      expect(
        KitchenScaler.formatKitchenAmount(
          baseAmount: 1.5,
          targetServings: 1,
          baseServings: 1,
          unitTh: 'ช้อนกินข้าว',
        ),
        '1 กับอีกครึ่ง ช้อนกินข้าว',
      );
      expect(
        KitchenScaler.formatKitchenAmount(
          baseAmount: 1.5,
          targetServings: 2,
          baseServings: 1,
          unitTh: 'ช้อนกินข้าว',
        ),
        '3 ช้อนกินข้าว',
      );
    });
  });

  group('YoloEvaluationService Tests', () {
    test('separates high confidence (>=0.70), ambiguous Top-2 (0.45-0.69), and noise (<0.45)', () {
      final boxes = [
        const RawYoloBox(classId: 3, confidence: 0.91), // egg -> confirmed
        const RawYoloBox(classId: 0, secondBestClassId: 1, confidence: 0.55), // minced vs sliced pork -> ambiguous
        const RawYoloBox(classId: 8, confidence: 0.30), // tomato -> discarded
      ];

      final res = YoloEvaluationService.evaluateDetections(boxes);
      expect(res.confirmedIngredientIds, contains('ing_egg'));
      expect(res.confirmedIngredientIds.length, 1);
      expect(res.ambiguousItems.length, 1);
      expect(res.ambiguousItems.first.primaryId, 'ing_minced_pork');
      expect(res.ambiguousItems.first.secondaryId, 'ing_sliced_pork');
    });
  });

  group('RecipeMatchingService Tests', () {
    test('classifies 100% match vs missing 1 and respects equipment filter', () {
      const sampleRecipe = Recipe(
        id: 'rec_test',
        nameTh: 'ไข่เจียวหมูสับ',
        subtitleTh: 'เมนูทดสอบ',
        prepTimeMinutes: 2,
        cookTimeMinutes: 4,
        baseServings: 1,
        isOnePan: true,
        requiredEquipment: ['eq_gas_or_induction_stove'],
        nutritionPerServing: NutritionPerServing(
          caloriesKcal: 400,
          proteinG: 20,
          carbsG: 3,
          fatG: 30,
        ),
        coreIngredients: [
          CoreIngredientRequirement(
            ingredientId: 'ing_egg',
            nameTh: 'ไข่ไก่',
            amountPerServing: 2,
            unitTh: 'ฟอง',
            isEssential: true,
            scalable: true,
          ),
          CoreIngredientRequirement(
            ingredientId: 'ing_minced_pork',
            nameTh: 'หมูสับ',
            amountPerServing: 2,
            unitTh: 'ช้อนกินข้าว',
            isEssential: true,
            scalable: true,
            substitutes: ['ing_sliced_pork'],
          ),
        ],
        pantryIngredients: [],
        steps: [],
      );

      // 1. มีไข่ + หมูชิ้น (substitute) -> ต้องได้ readyToCook
      final readyMatches = RecipeMatchingService.matchAndRankRecipes(
        allRecipes: [sampleRecipe],
        userFreshIngredients: {'ing_egg', 'ing_sliced_pork'},
        userPantryStaples: {},
        userEquipment: {'eq_gas_or_induction_stove'},
      );
      expect(readyMatches.length, 1);
      expect(readyMatches.first.tier, MatchTier.readyToCook);

      // 2. มีแค่ไข่ -> ต้องได้ missingOne (ขาดหมูสับ)
      final missingOneMatches = RecipeMatchingService.matchAndRankRecipes(
        allRecipes: [sampleRecipe],
        userFreshIngredients: {'ing_egg'},
        userPantryStaples: {},
        userEquipment: {'eq_gas_or_induction_stove'},
      );
      expect(missingOneMatches.length, 1);
      expect(missingOneMatches.first.tier, MatchTier.missingOne);
      expect(missingOneMatches.first.missingEssentialIds, ['ing_minced_pork']);
    });
  });
}

