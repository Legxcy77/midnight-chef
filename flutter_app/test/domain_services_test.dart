import 'package:flutter_test/flutter_test.dart';
import 'package:midnight_chef/core/utils/kitchen_scaler.dart';
import 'package:midnight_chef/data/services/mock_snap_detect_service.dart';
import 'package:midnight_chef/domain/models/recipe_models.dart';
import 'package:midnight_chef/domain/services/recipe_matching_service.dart';
import 'package:midnight_chef/domain/services/yolo_evaluation_service.dart';

void main() {
  const testCatalog = IngredientsCatalog(
    freshIngredients: [
      FreshIngredientCatalogItem(
        id: 'ing_minced_pork',
        yoloClassId: 0,
        yoloLabel: 'minced_pork',
        nameTh: 'หมูสับ',
        category: 'meat',
        icon: '🥩',
        allergens: ['contains_pork'],
        allergenVerified: true,
      ),
      FreshIngredientCatalogItem(
        id: 'ing_egg',
        yoloClassId: 3,
        yoloLabel: 'egg',
        nameTh: 'ไข่ไก่',
        category: 'egg_dairy',
        icon: '🥚',
        allergens: ['contains_egg'],
        allergenVerified: true,
      ),
    ],
    pantryStaples: [
      PantryCatalogItem(
        id: 'pan_fish_sauce',
        nameTh: 'น้ำปลา',
        defaultChecked: true,
        allergens: ['contains_seafood'],
        allergenVerified: true,
      ),
    ],
    equipmentCatalog: [
      EquipmentCatalogItem(
        id: 'eq_gas_or_induction_stove',
        nameTh: 'เตาแก๊ส',
        icon: '🍳',
        capabilities: ['pan_fry', 'stir_fry'],
      ),
    ],
  );

  group('KitchenScaler v2.0 Tests', () {
    test('scales condiments conservatively and clamps to min/max bounds', () {
      final largeCondiment = KitchenScaler.scaleQuantity(
        baseAmount: 2.0,
        targetServings: 1,
        baseServings: 1,
        portion: RoughPortion.large,
        unitTh: 'ช้อนกินข้าว',
        isCondiment: true,
        minAmount: 0.5,
        maxAmount: 2.5,
      );
      expect(largeCondiment.value, 2.5);
    });
  });

  group('SnapDetect & Human Confirmation Tests', () {
    test('disposes camera immediately after still-image capture', () async {
      final service = MockSnapDetectService();
      final res = await service.captureAndDetect(torchEnabled: true);
      expect(service.isCameraOpen, isFalse);
      expect(res.detections, isNotEmpty);
      expect(res.detections.first.isFoodSafetyVerified, isFalse);
    });

    test('YoloEvaluationService keeps detections separate from KitchenIngredient', () {
      final res = YoloEvaluationService.evaluateDetections(
        rawDetections: const [
          DetectedIngredient(yoloClassId: 3, yoloLabel: 'egg', confidence: 0.91),
          DetectedIngredient(
            yoloClassId: 0,
            yoloLabel: 'minced_pork',
            confidence: 0.60,
            secondBestClassId: 1,
          ),
        ],
        catalog: testCatalog,
      );
      expect(res.highConfidenceDetections.length, 1);
      expect(res.ambiguousItems.length, 1);
    });
  });

  group('3-Tier RecipeMatchingService Tests', () {
    const sampleRecipe = Recipe(
      id: 'rec_test_omelet',
      nameTh: 'ไข่เจียวหมูสับ',
      subtitleTh: 'ทดสอบ',
      prepTimeMinutes: 2,
      cookTimeMinutes: 4,
      baseServings: 1,
      isOnePan: true,
      requiredEquipment: ['eq_gas_or_induction_stove'],
      requiredCapabilities: ['pan_fry'],
      allergens: ['contains_egg', 'contains_pork', 'contains_seafood'],
      allergenVerified: true,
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
        ),
      ],
      pantryIngredients: [
        PantryIngredientRequirement(
          pantryId: 'pan_fish_sauce',
          nameTh: 'น้ำปลา',
          amountPerServing: 0.5,
          unitTh: 'ช้อนกินข้าว',
          visualMeasurementHintTh: '',
        ),
      ],
      steps: [],
    );

    test('Tier 1 excludes recipe violating dietary restrictions (seafood/pork)', () {
      final matches = RecipeMatchingService.matchAndRankRecipes(
        allRecipes: [sampleRecipe],
        userIngredients: const [
          KitchenIngredient(
            canonicalId: 'ing_egg',
            nameTh: 'ไข่ไก่',
            userConfirmed: true,
          ),
          KitchenIngredient(
            canonicalId: 'ing_minced_pork',
            nameTh: 'หมูสับ',
            userConfirmed: true,
          ),
        ],
        kitchenProfile: const UserKitchenProfile(
          pantryIds: {'pan_fish_sauce'},
          equipmentIds: {'eq_gas_or_induction_stove'},
          dietaryRestrictions: {'contains_seafood'},
        ),
        catalog: testCatalog,
      );
      expect(matches, isEmpty);
    });

    test('ignores unconfirmed KitchenIngredient objects', () {
      final matches = RecipeMatchingService.matchAndRankRecipes(
        allRecipes: [sampleRecipe],
        userIngredients: const [
          KitchenIngredient(
            canonicalId: 'ing_egg',
            nameTh: 'ไข่ไก่',
            userConfirmed: false,
          ),
          KitchenIngredient(
            canonicalId: 'ing_minced_pork',
            nameTh: 'หมูสับ',
            userConfirmed: true,
          ),
        ],
        kitchenProfile: const UserKitchenProfile(
          pantryIds: {'pan_fish_sauce'},
          equipmentIds: {'eq_gas_or_induction_stove'},
        ),
        catalog: testCatalog,
      );
      expect(matches.length, 1);
      expect(matches.first.tier, MatchTier.missingOne);
      expect(matches.first.missingEssentialIds, ['ing_egg']);
    });
  });
}
