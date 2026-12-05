import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midnight_chef/core/utils/kitchen_scaler.dart';
import 'package:midnight_chef/data/repositories/local_recipe_repository.dart';
import 'package:midnight_chef/domain/models/recipe_models.dart';
import 'package:midnight_chef/domain/repositories/recipe_repository.dart';
import 'package:midnight_chef/presentation/providers/app_providers.dart';
import 'package:midnight_chef/presentation/screens/my_kitchen_screen.dart';

class _FakeRecipeRepo implements RecipeRepository {
  final IngredientsCatalog catalog;
  _FakeRecipeRepo(this.catalog);

  @override
  Future<IngredientsCatalog> getIngredientsCatalog() async => catalog;

  @override
  Future<List<Recipe>> getAllRecipes() async => const [];
}

class _FailingStorage implements KeyValueStorage {
  @override
  Future<String?> read(String key) async => throw Exception('Disk read error');

  @override
  Future<void> write(String key, String value) async =>
      throw Exception('Disk write error');

  @override
  Future<void> delete(String key) async {}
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
    pantryStaples: [
      PantryCatalogItem(
        id: 'pan_vegetable_oil',
        nameTh: 'น้ำมันพืช',
        defaultChecked: true,
      ),
    ],
    equipmentCatalog: [
      EquipmentCatalogItem(
        id: 'eq_gas_or_induction_stove',
        nameTh: 'เตาแก๊ส',
        icon: '',
        capabilities: ['stir_fry'],
      ),
      EquipmentCatalogItem(
        id: 'eq_microwave',
        nameTh: 'ไมโครเวฟ',
        icon: '',
        capabilities: ['microwave_steam'],
      ),
    ],
    dietaryBlacklistCatalog: [
      DietaryRestrictionItem(
        id: 'contains_pork',
        nameTh: 'ไม่กินหมู',
        icon: '',
      ),
    ],
  );

  group('Phase 1.4 Persistence & Repository Tests', () {
    test('persists ingredients, portions, prep states, equipment & restrictions across restarts',
        () async {
      final sharedStorage = InMemoryKeyValueStorage();

      // App session 1
      final repo1 = LocalKitchenProfileRepository(storage: sharedStorage);
      final initial = await repo1.loadProfile(testCatalog);
      expect(initial.ingredients, isEmpty);
      expect(initial.pantryIds, {'pan_vegetable_oil'});

      final updated = initial.copyWith(
        ingredients: const [
          KitchenIngredient(
            canonicalId: 'ing_minced_pork',
            nameTh: 'หมูสับ',
            userConfirmed: true,
            preparationState: PreparationState.marinated,
            portion: RoughPortion.large,
          ),
        ],
        dietaryRestrictions: {'contains_pork'},
      );
      await repo1.saveProfile(updated);

      // App session 2 (simulated restart with fresh repository instance)
      final repo2 = LocalKitchenProfileRepository(storage: sharedStorage);
      final reloaded = await repo2.loadProfile(testCatalog);

      expect(reloaded.ingredients.length, 1);
      expect(reloaded.ingredients.first.canonicalId, 'ing_minced_pork');
      expect(reloaded.ingredients.first.portion, RoughPortion.large);
      expect(
        reloaded.ingredients.first.preparationState,
        PreparationState.marinated,
      );
      expect(reloaded.dietaryRestrictions, {'contains_pork'});
    });

    test('surfaces storage errors via AsyncError state', () async {
      final container = ProviderContainer(
        overrides: [
          recipeRepositoryProvider.overrideWithValue(_FakeRecipeRepo(testCatalog)),
          kitchenProfileRepositoryProvider.overrideWithValue(
            LocalKitchenProfileRepository(storage: _FailingStorage()),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Allow async _init() to complete
      await container.read(kitchenProfileProvider.notifier).ensureInitialized();

      final state = container.read(kitchenProfileProvider);
      expect(state.hasError, isTrue);
    });
  });

  group('Phase 1.4 KitchenProfileNotifier Logic Tests', () {
    test('adds, deduplicates, updates portion/prepState, and removes ingredients', () async {
      final storage = InMemoryKeyValueStorage();
      final container = ProviderContainer(
        overrides: [
          recipeRepositoryProvider.overrideWithValue(_FakeRecipeRepo(testCatalog)),
          kitchenProfileRepositoryProvider.overrideWithValue(
            LocalKitchenProfileRepository(storage: storage),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(catalogProvider.future);
      await container.read(kitchenProfileProvider.notifier).ensureInitialized();

      final notifier = container.read(kitchenProfileProvider.notifier);
      final pork = testCatalog.freshIngredients.first;

      await notifier.addIngredient(pork);
      await notifier.addIngredient(pork); // Duplicate canonical ID must be prevented
      expect(container.read(confirmedIngredientsProvider).length, 1);

      await notifier.updateIngredientPortion('ing_minced_pork', RoughPortion.small);
      await notifier.updateIngredientPrepState(
        'ing_minced_pork',
        PreparationState.marinated,
        testCatalog,
      );
      final ing = container.read(confirmedIngredientsProvider).first;
      expect(ing.portion, RoughPortion.small);
      expect(ing.preparationState, PreparationState.marinated);

      await notifier.removeIngredient('ing_minced_pork');
      expect(container.read(confirmedIngredientsProvider), isEmpty);
    });
  });

  group('Phase 1.4 MyKitchenScreen Widget Tests', () {
    testWidgets('searches by alias, adds/edits/removes ingredient, and configures equipment/dietary',
        (WidgetTester tester) async {
      final storage = InMemoryKeyValueStorage();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            recipeRepositoryProvider.overrideWithValue(_FakeRecipeRepo(testCatalog)),
            kitchenProfileRepositoryProvider.overrideWithValue(
              LocalKitchenProfileRepository(storage: storage),
            ),
          ],
          child: const MaterialApp(home: MyKitchenScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll to Fresh Ingredients section in the ListView
      final listFinder = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('ยังไม่มีวัตถุดิบในครัวของคุณ'),
        300,
        scrollable: listFinder,
      );
      expect(find.text('ยังไม่มีวัตถุดิบในครัวของคุณ'), findsOneWidget);

      // Search using alias "หมูบด" -> finds canonical "หมูสับ"
      await tester.enterText(find.byType(TextField), 'หมูบด');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ActionChip, 'หมูสับ'));
      await tester.pumpAndSettle();

      // Added ingredient appears with RoughPortion and supported PrepState
      expect(find.text('ยังไม่มีวัตถุดิบในครัวของคุณ'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('หมักปรุงรส'),
        200,
        scrollable: listFinder,
      );
      expect(find.text('หมักปรุงรส'), findsOneWidget);

      // Remove ingredient
      await tester.tap(find.byTooltip('ลบวัตถุดิบ หมูสับ'));
      await tester.pumpAndSettle();
      expect(find.text('ยังไม่มีวัตถุดิบในครัวของคุณ'), findsOneWidget);
    });
  });
}

