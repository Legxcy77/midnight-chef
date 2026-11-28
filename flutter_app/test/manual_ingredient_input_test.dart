import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midnight_chef/core/utils/kitchen_scaler.dart';
import 'package:midnight_chef/data/repositories/local_recipe_repository.dart';
import 'package:midnight_chef/domain/models/recipe_models.dart';
import 'package:midnight_chef/domain/repositories/recipe_repository.dart';
import 'package:midnight_chef/domain/services/recipe_matching_service.dart';
import 'package:midnight_chef/presentation/providers/app_providers.dart';
import 'package:midnight_chef/presentation/screens/manual_ingredient_input_screen.dart';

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
        id: 'ing_minced_pork',
        yoloClassId: 0,
        yoloLabel: 'minced_pork',
        nameTh: 'หมูสับ',
        aliases: ['หมูบด', 'เนื้อหมูสับ'],
        category: 'meat',
        icon: '',
        allergens: ['contains_pork'],
        allergenVerified: true,
        supportedPrepStates: [PreparationState.raw, PreparationState.marinated],
      ),
      FreshIngredientCatalogItem(
        id: 'ing_egg',
        yoloClassId: 3,
        yoloLabel: 'egg',
        nameTh: 'ไข่ไก่',
        aliases: ['ไข่'],
        category: 'egg_dairy',
        icon: '',
        allergens: ['contains_egg'],
        allergenVerified: true,
        supportedPrepStates: [PreparationState.raw],
      ),
    ],
    pantryStaples: [],
    equipmentCatalog: [
      EquipmentCatalogItem(
        id: 'eq_gas_or_induction_stove',
        nameTh: 'เตาแก๊ส',
        icon: '',
        capabilities: ['pan_fry'],
      ),
    ],
  );

  const testRecipe = Recipe(
    id: 'rec_omelet',
    nameTh: 'ไข่เจียวหมูสับ',
    subtitleTh: 'ทดสอบ',
    prepTimeMinutes: 2,
    cookTimeMinutes: 4,
    baseServings: 1,
    isOnePan: true,
    requiredEquipment: ['eq_gas_or_induction_stove'],
    requiredCapabilities: ['pan_fry'],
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

  group('Phase 1.5 Canonical Search Unit Tests', () {
    test('searches by canonical ID, Thai name, alias, YOLO label, empty, and no-results', () {
      expect(
        testCatalog.searchFreshIngredients('ing_minced_pork').map((e) => e.id),
        ['ing_minced_pork'],
      );
      expect(
        testCatalog.searchFreshIngredients('ไข่ไก่').map((e) => e.id),
        ['ing_egg'],
      );
      expect(
        testCatalog.searchFreshIngredients('หมูบด').map((e) => e.id),
        ['ing_minced_pork'],
      );
      expect(
        testCatalog.searchFreshIngredients('minced_pork').map((e) => e.id),
        ['ing_minced_pork'],
      );
      expect(testCatalog.searchFreshIngredients('').length, 2);
      expect(testCatalog.searchFreshIngredients('ปลาแซลมอน'), isEmpty);
    });
  });

  group('Phase 1.5 Integration & Persistence Tests', () {
    test('manual upsert deduplicates canonical IDs, persists, and propagates to RecipeMatchingService',
        () async {
      final sharedStorage = InMemoryKeyValueStorage();
      final container = ProviderContainer(
        overrides: [
          recipeRepositoryProvider.overrideWithValue(
            _FakeRecipeRepo(testCatalog, [testRecipe]),
          ),
          kitchenProfileRepositoryProvider.overrideWithValue(
            LocalKitchenProfileRepository(storage: sharedStorage),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(catalogProvider.future);
      await container.read(allRecipesProvider.future);
      await container.read(kitchenProfileProvider.notifier).ensureInitialized();

      final notifier = container.read(kitchenProfileProvider.notifier);

      // Upsert duplicates + unsupported prep state -> must deduplicate and clamp prep state
      await notifier.upsertConfirmedIngredients(
        const [
          KitchenIngredient(
            canonicalId: 'ing_minced_pork',
            nameTh: 'หมูสับ',
            userConfirmed: true,
            portion: RoughPortion.large,
            preparationState: PreparationState.marinated,
            source: IngredientSource.manualSearch,
          ),
          KitchenIngredient(
            canonicalId: 'ing_minced_pork',
            nameTh: 'หมูบด',
            userConfirmed: true,
            portion: RoughPortion.large,
            preparationState: PreparationState.marinated,
            source: IngredientSource.manualSearch,
          ),
          KitchenIngredient(
            canonicalId: 'ing_egg',
            nameTh: 'ไข่ไก่',
            userConfirmed: true,
            portion: RoughPortion.small,
            preparationState: PreparationState.canned, // unsupported for egg -> falls back to raw
            source: IngredientSource.manualSearch,
          ),
        ],
        testCatalog,
      );

      final confirmed = container.read(confirmedIngredientsProvider);
      expect(confirmed.length, 2);
      expect(
        confirmed.firstWhere((e) => e.canonicalId == 'ing_egg').preparationState,
        PreparationState.raw,
      );

      // Matched recipes must immediately reflect readyToCook
      final matches = container.read(matchedRecipesProvider).requireValue;
      expect(matches.length, 1);
      expect(matches.first.tier, MatchTier.readyToCook);

      // Verify persisted in sharedStorage
      final reloadedRepo = LocalKitchenProfileRepository(storage: sharedStorage);
      final reloaded = await reloadedRepo.loadProfile(testCatalog);
      expect(reloaded.ingredients.length, 2);
    });
  });

  group('Phase 1.5 ManualIngredientInputScreen Widget Tests', () {
    testWidgets('searches by alias, prevents duplicate selection, sets portion/prep, and confirms',
        (WidgetTester tester) async {
      final storage = InMemoryKeyValueStorage();
      final container = ProviderContainer(
        overrides: [
          recipeRepositoryProvider.overrideWithValue(
            _FakeRecipeRepo(testCatalog, [testRecipe]),
          ),
          kitchenProfileRepositoryProvider.overrideWithValue(
            LocalKitchenProfileRepository(storage: storage),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: ManualIngredientInputScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Search with no results -> clear
      await tester.enterText(find.byType(TextField), 'ไม่มีในระบบ');
      await tester.pumpAndSettle();
      expect(find.textContaining('ไม่พบวัตถุดิบที่ตรงกับคำค้นหา'), findsOneWidget);

      await tester.tap(find.byTooltip('ล้างคำค้นหา'));
      await tester.pumpAndSettle();

      // Search by alias "หมูบด" -> tap canonical "หมูสับ" twice -> duplicate prevented
      await tester.enterText(find.byType(TextField), 'หมูบด');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ActionChip, 'หมูสับ'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ActionChip, 'หมูสับ'));
      await tester.pumpAndSettle();

      expect(find.text('วัตถุดิบที่เลือกไว้ (1)'), findsOneWidget);

      // Select Large portion & Marinated prep state
      final largeChip = find.widgetWithText(ChoiceChip, 'เยอะ');
      await tester.ensureVisible(largeChip);
      await tester.pumpAndSettle();
      await tester.tap(largeChip);
      await tester.pumpAndSettle();
      final marinatedChip = find.widgetWithText(ChoiceChip, 'หมักปรุงรส');
      await tester.ensureVisible(marinatedChip);
      await tester.pumpAndSettle();
      await tester.tap(marinatedChip);
      await tester.pumpAndSettle();

      // Confirm & save into KitchenProfileNotifier
      await tester.tap(find.text('ยืนยันวัตถุดิบ (1 รายการ)'));
      await tester.pumpAndSettle();

      final saved = container.read(confirmedIngredientsProvider);
      expect(saved.length, 1);
      expect(saved.first.canonicalId, 'ing_minced_pork');
      expect(saved.first.portion, RoughPortion.large);
      expect(saved.first.preparationState, PreparationState.marinated);
      expect(saved.first.userConfirmed, isTrue);
    });
  });
}

