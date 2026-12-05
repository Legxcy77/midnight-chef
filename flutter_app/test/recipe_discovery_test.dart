import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midnight_chef/core/utils/kitchen_scaler.dart';
import 'package:midnight_chef/data/repositories/local_recipe_repository.dart';
import 'package:midnight_chef/domain/models/recipe_models.dart';
import 'package:midnight_chef/domain/repositories/recipe_repository.dart';
import 'package:midnight_chef/domain/services/recipe_matching_service.dart';
import 'package:midnight_chef/presentation/providers/app_providers.dart';
import 'package:midnight_chef/presentation/screens/recipe_detail_screen.dart';
import 'package:midnight_chef/presentation/screens/recipe_discovery_screen.dart';

class _FakeRecipeRepo implements RecipeRepository {
  final IngredientsCatalog catalog;
  final List<Recipe> recipes;
  _FakeRecipeRepo(this.catalog, this.recipes);

  @override
  Future<IngredientsCatalog> getIngredientsCatalog() async => catalog;

  @override
  Future<List<Recipe>> getAllRecipes() async => recipes;
}

void main() {
  const testCatalog = IngredientsCatalog(
    freshIngredients: [
      FreshIngredientCatalogItem(
        id: 'ing_egg',
        yoloClassId: 3,
        yoloLabel: 'egg',
        nameTh: 'ไข่ไก่',
        category: 'egg_dairy',
        icon: '',
        allergens: ['contains_egg'],
        allergenVerified: true,
      ),
      FreshIngredientCatalogItem(
        id: 'ing_minced_pork',
        yoloClassId: 0,
        yoloLabel: 'minced_pork',
        nameTh: 'หมูสับ',
        category: 'meat',
        icon: '',
        allergens: ['contains_pork'],
        allergenVerified: true,
      ),
    ],
    pantryStaples: [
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
        id: 'eq_microwave',
        nameTh: 'ไมโครเวฟ',
        icon: '',
        capabilities: ['microwave_steam'],
      ),
      EquipmentCatalogItem(
        id: 'eq_gas_or_induction_stove',
        nameTh: 'เตาแก๊ส',
        icon: '',
        capabilities: ['pan_fry'],
      ),
    ],
  );

  const soloMicrowaveEgg = Recipe(
    id: 'rec_solo_egg',
    nameTh: 'ไข่ตุ๋นไมโครเวฟ',
    subtitleTh: 'ทำง่ายใน 6 นาที',
    prepTimeMinutes: 2,
    cookTimeMinutes: 4,
    baseServings: 1,
    isOnePan: true,
    isSoloSurvival: true,
    requiredEquipment: ['eq_microwave'],
    requiredCapabilities: ['microwave_steam'],
    leftoverTags: ['ใช้ไข่ที่เหลือ'],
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
    ],
    pantryIngredients: [
      PantryIngredientRequirement(
        pantryId: 'pan_light_soy_sauce',
        nameTh: 'ซีอิ๊วขาว',
        amountPerServing: 1.0,
        unitTh: 'ช้อนกินข้าว',
        visualMeasurementHintTh: '',
      ),
    ],
    steps: [
      CookingStep(
        stepNumber: 1,
        phase: 'prep',
        titleTh: 'ตีไข่',
        instructionTh: 'ตีไข่กับน้ำเปล่า',
        visualCueTh: 'เข้ากันดี',
      ),
      CookingStep(
        stepNumber: 2,
        phase: 'cook',
        titleTh: 'เวฟ',
        instructionTh: 'เข้าไมโครเวฟ 4 นาที',
        visualCueTh: 'สุกเนียน',
        timerSeconds: 240,
      ),
    ],
  );

  const porkOmeletMissingPork = Recipe(
    id: 'rec_pork_omelet',
    nameTh: 'ไข่เจียวหมูสับ',
    subtitleTh: 'ต้องมีไข่และหมูสับ',
    prepTimeMinutes: 3,
    cookTimeMinutes: 9, // total 12 min
    baseServings: 1,
    isOnePan: true,
    requiredEquipment: ['eq_gas_or_induction_stove'],
    requiredCapabilities: ['pan_fry'],
    leftoverTags: ['ใช้หมูสับที่เหลือ'],
    allergens: ['contains_egg', 'contains_pork'],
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
    pantryIngredients: [],
    steps: [],
  );

  group('Phase 1.6 Discovery Providers, Filters & Reactivity Tests', () {
    test('loads recipes, reacts to profile/ingredient/dietary changes, and applies filters without bypassing Tier 1',
        () async {
      final storage = InMemoryKeyValueStorage();
      final container = ProviderContainer(
        overrides: [
          recipeRepositoryProvider.overrideWithValue(
            _FakeRecipeRepo(testCatalog, [soloMicrowaveEgg, porkOmeletMissingPork]),
          ),
          kitchenProfileRepositoryProvider.overrideWithValue(
            LocalKitchenProfileRepository(storage: storage),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(catalogProvider.future);
      await container.read(allRecipesProvider.future);
      await container.read(kitchenProfileProvider.notifier).ensureInitialized();

      final notifier = container.read(kitchenProfileProvider.notifier);

      // Add only egg -> soloMicrowaveEgg is Ready (Solo Survival), porkOmeletMissingPork is Missing One (หมูสับ)
      await notifier.addIngredient(testCatalog.freshIngredients.first);
      var matches = container.read(matchedRecipesProvider).requireValue;
      expect(matches.length, 2);
      expect(matches.first.tier, MatchTier.readyToCook);
      expect(matches.first.isSoloSurvival, isTrue);
      expect(matches.last.tier, MatchTier.missingOne);
      expect(matches.last.missingEssentialIds, ['ing_minced_pork']);

      // Filter <= 10 min -> excludes 12-min porkOmeletMissingPork
      container.read(filterMaxDurationMinutesProvider.notifier).state = 10;
      matches = container.read(matchedRecipesProvider).requireValue;
      expect(matches.length, 1);
      expect(matches.first.recipe.id, 'rec_solo_egg');

      // Reset duration filter, enable dietary restriction 'contains_pork' -> Tier 1 excludes porkOmeletMissingPork
      container.read(filterMaxDurationMinutesProvider.notifier).state = null;
      await notifier.toggleDietaryRestriction('contains_pork');
      matches = container.read(matchedRecipesProvider).requireValue;
      expect(matches.length, 1);
      expect(matches.first.recipe.id, 'rec_solo_egg');
    });
  });

  group('Phase 1.6 RecipeDiscoveryScreen & RecipeDetailScreen Widget Tests', () {
    testWidgets('displays Ready to Cook, Missing One with missing ingredient name, and Detail scaling',
        (WidgetTester tester) async {
      final storage = InMemoryKeyValueStorage();
      final container = ProviderContainer(
        overrides: [
          recipeRepositoryProvider.overrideWithValue(
            _FakeRecipeRepo(testCatalog, [soloMicrowaveEgg, porkOmeletMissingPork]),
          ),
          kitchenProfileRepositoryProvider.overrideWithValue(
            LocalKitchenProfileRepository(storage: storage),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(catalogProvider.future);
      await container.read(allRecipesProvider.future);
      await container.read(kitchenProfileProvider.notifier).ensureInitialized();
      await container
          .read(kitchenProfileProvider.notifier)
          .addIngredient(testCatalog.freshIngredients.first); // egg

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: RecipeDiscoveryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Tab 1: Ready to Cook shows ไข่ตุ๋นไมโครเวฟ + Solo Survival
      expect(find.text('ไข่ตุ๋นไมโครเวฟ'), findsOneWidget);
      expect(find.text('Solo Survival'), findsWidgets);

      // Switch to Tab 2: Missing One -> shows ไข่เจียวหมูสับ & missing ingredient name "หมูสับ"
      await tester.tap(find.textContaining('ขาด 1 อย่าง'));
      await tester.pumpAndSettle();
      expect(find.text('ไข่เจียวหมูสับ'), findsOneWidget);
      expect(find.textContaining('หมูสับ'), findsWidgets);

      // Switch back to Tab 1 and open RecipeDetailScreen
      await tester.tap(find.textContaining('ทำได้เลย'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('ไข่ตุ๋นไมโครเวฟ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ไข่ตุ๋นไมโครเวฟ'));
      await tester.pumpAndSettle();

      expect(find.byType(RecipeDetailScreen), findsOneWidget);
      expect(find.text('ไมโครเวฟ'), findsOneWidget);
      expect(find.text('200 kcal'), findsOneWidget);

      // Increment servings to 2 -> calories scale to 400 kcal
      await tester.scrollUntilVisible(
        find.byIcon(Icons.add),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('400 kcal'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('400 kcal'), findsOneWidget);
    });
  });
}

