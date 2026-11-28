import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midnight_chef/core/utils/kitchen_scaler.dart';
import 'package:midnight_chef/data/repositories/local_recipe_repository.dart';
import 'package:midnight_chef/data/services/mock_snap_detect_service.dart';
import 'package:midnight_chef/domain/models/recipe_models.dart';
import 'package:midnight_chef/domain/repositories/recipe_repository.dart';
import 'package:midnight_chef/domain/services/recipe_matching_service.dart';
import 'package:midnight_chef/domain/services/yolo_evaluation_service.dart';
import 'package:midnight_chef/presentation/providers/app_providers.dart';

class _FakeRecipeRepository implements RecipeRepository {
  final IngredientsCatalog catalog;
  final List<Recipe> recipes;
  _FakeRecipeRepository(this.catalog, this.recipes);

  @override
  Future<IngredientsCatalog> getIngredientsCatalog() async => catalog;

  @override
  Future<List<Recipe>> getAllRecipes() async => recipes;
}

void main() {
  const testCatalog = IngredientsCatalog(
    freshIngredients: [
      FreshIngredientCatalogItem(
        id: 'ing_minced_pork',
        yoloClassId: 0,
        yoloLabel: 'minced_pork',
        nameTh: 'หมูสับ',
        aliases: ['หมูบด'],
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
        aliases: ['ไข่'],
        category: 'egg_dairy',
        icon: '🥚',
        allergens: ['contains_egg'],
        allergenVerified: true,
      ),
      FreshIngredientCatalogItem(
        id: 'ing_mystery_sauce',
        yoloClassId: 99,
        yoloLabel: 'mystery',
        nameTh: 'ซอสปริศนา',
        category: 'other',
        icon: '❓',
        allergens: [],
        allergenVerified: false,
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
      PantryCatalogItem(
        id: 'pan_light_soy_sauce',
        nameTh: 'ซีอิ๊วขาว',
        defaultChecked: true,
        allergens: ['contains_soy'],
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
      EquipmentCatalogItem(
        id: 'eq_microwave',
        nameTh: 'ไมโครเวฟ',
        icon: '📟',
        capabilities: ['microwave_steam'],
      ),
    ],
  );

  group('Model Deserialization & Canonicalization Tests', () {
    test('deserializes catalog and resolves canonical ingredient by alias', () {
      final parsed = IngredientsCatalog.fromJson({
        'fresh_ingredients': [
          {
            'id': 'ing_minced_pork',
            'yolo_class_id': 0,
            'yolo_label': 'minced_pork',
            'name_th': 'หมูสับ',
            'aliases': ['หมูบด'],
            'category': 'meat',
            'icon': '🥩',
            'allergens': ['contains_pork'],
            'allergen_verified': true,
          }
        ],
        'pantry_staples': [],
        'equipment_catalog': [],
      });

      expect(parsed.resolveFreshByQuery('หมูบด')?.id, 'ing_minced_pork');
      expect(parsed.resolveFreshByQuery('minced_pork')?.id, 'ing_minced_pork');
      expect(parsed.freshIngredients.first.allergens, ['contains_pork']);
    });
  });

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

  group('3-Tier RecipeMatchingService & Safety Tests', () {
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

    const soloEggRecipe = Recipe(
      id: 'rec_solo_egg',
      nameTh: 'ไข่ตุ๋นไมโครเวฟ',
      subtitleTh: 'Solo Survival',
      prepTimeMinutes: 2,
      cookTimeMinutes: 4,
      baseServings: 1,
      isOnePan: true,
      isSoloSurvival: true,
      requiredEquipment: ['eq_microwave'],
      requiredCapabilities: ['microwave_steam'],
      allergens: ['contains_egg', 'contains_soy'],
      allergenVerified: true,
      nutritionPerServing: NutritionPerServing(
        caloriesKcal: 200,
        proteinG: 14,
        carbsG: 2,
        fatG: 14,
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
          amountPerServing: 1,
          unitTh: 'ช้อนกินข้าว',
          isEssential: false,
          scalable: true,
        ),
      ],
      pantryIngredients: [
        PantryIngredientRequirement(
          pantryId: 'pan_light_soy_sauce',
          nameTh: 'ซีอิ๊วขาว',
          amountPerServing: 1,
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
          KitchenIngredient(canonicalId: 'ing_egg', nameTh: 'ไข่ไก่', userConfirmed: true),
          KitchenIngredient(canonicalId: 'ing_minced_pork', nameTh: 'หมูสับ', userConfirmed: true),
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

    test('Tier 1 conservatively rejects unverified allergen recipe when user has restrictions', () {
      const unverifiedRecipe = Recipe(
        id: 'rec_unverified',
        nameTh: 'เมนูไม่ยืนยันสารก่อภูมิแพ้',
        subtitleTh: '',
        prepTimeMinutes: 1,
        cookTimeMinutes: 2,
        baseServings: 1,
        isOnePan: true,
        requiredEquipment: ['eq_microwave'],
        requiredCapabilities: ['microwave_steam'],
        allergens: [],
        allergenVerified: false,
        nutritionPerServing: NutritionPerServing(caloriesKcal: 100, proteinG: 5, carbsG: 5, fatG: 5),
        coreIngredients: [
          CoreIngredientRequirement(
            ingredientId: 'ing_mystery_sauce',
            nameTh: 'ซอสปริศนา',
            amountPerServing: 1,
            unitTh: 'ช้อน',
            isEssential: true,
            scalable: false,
          ),
        ],
        pantryIngredients: [],
        steps: [],
      );

      final matches = RecipeMatchingService.matchAndRankRecipes(
        allRecipes: [unverifiedRecipe],
        userIngredients: const [
          KitchenIngredient(canonicalId: 'ing_mystery_sauce', nameTh: 'ซอสปริศนา', userConfirmed: true),
        ],
        kitchenProfile: const UserKitchenProfile(
          pantryIds: {},
          equipmentIds: {'eq_microwave'},
          dietaryRestrictions: {'contains_nuts'},
        ),
        catalog: testCatalog,
      );
      expect(matches, isEmpty);
    });

    test('Tier 2 matches Solo Survival without counting optional ingredients as missing', () {
      final matches = RecipeMatchingService.matchAndRankRecipes(
        allRecipes: [soloEggRecipe],
        userIngredients: const [
          KitchenIngredient(canonicalId: 'ing_egg', nameTh: 'ไข่ไก่', userConfirmed: true),
        ],
        kitchenProfile: const UserKitchenProfile(
          pantryIds: {},
          equipmentIds: {'eq_microwave'},
        ),
        catalog: testCatalog,
      );
      expect(matches.length, 1);
      expect(matches.first.tier, MatchTier.readyToCook);
      expect(matches.first.isSoloSurvival, isTrue);
    });

    test('ignores unconfirmed KitchenIngredient objects', () {
      final matches = RecipeMatchingService.matchAndRankRecipes(
        allRecipes: [sampleRecipe],
        userIngredients: const [
          KitchenIngredient(canonicalId: 'ing_egg', nameTh: 'ไข่ไก่', userConfirmed: false),
          KitchenIngredient(canonicalId: 'ing_minced_pork', nameTh: 'หมูสับ', userConfirmed: true),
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

    test('Riverpod matchedRecipesProvider wires mock repository cleanly', () async {
      final container = ProviderContainer(
        overrides: [
          recipeRepositoryProvider.overrideWithValue(
            _FakeRecipeRepository(testCatalog, [soloEggRecipe]),
          ),
          kitchenProfileRepositoryProvider.overrideWithValue(
            LocalKitchenProfileRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(catalogProvider.future);
      await container.read(allRecipesProvider.future);
      await container.read(kitchenProfileProvider.notifier).ensureInitialized();

      final matches = container.read(matchedRecipesProvider).requireValue;
      expect(matches.length, 1);
      expect(matches.first.recipe.id, 'rec_solo_egg');
    });
  });
}
