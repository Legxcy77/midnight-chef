import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midnight_chef/core/utils/kitchen_scaler.dart';
import 'package:midnight_chef/data/repositories/local_recipe_repository.dart';
import 'package:midnight_chef/domain/models/recipe_models.dart';
import 'package:midnight_chef/domain/repositories/recipe_repository.dart';
import 'package:midnight_chef/presentation/providers/app_providers.dart';
import 'package:midnight_chef/presentation/screens/manual_ingredient_input_screen.dart';

class _FakeRecipeRepo implements RecipeRepository {
  final IngredientsCatalog catalog;
  _FakeRecipeRepo(this.catalog);

  @override
  Future<IngredientsCatalog> getIngredientsCatalog() async => catalog;

  @override
  Future<List<Recipe>> getAllRecipes() async => const [];
}

class _FlakyStorage implements KeyValueStorage {
  final Map<String, String> _store = {};
  bool shouldFailWrites = false;
  int writeCount = 0;

  @override
  Future<String?> read(String key) async => _store[key];

  @override
  Future<void> write(String key, String value) async {
    writeCount++;
    if (shouldFailWrites) {
      throw Exception('Simulated disk write failure');
    }
    _store[key] = value;
  }

  @override
  Future<void> delete(String key) async => _store.remove(key);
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
        id: 'eq_microwave',
        nameTh: 'ไมโครเวฟ',
        icon: '',
        capabilities: ['microwave_steam'],
      ),
    ],
  );

  group('Phase 1.10 Atomic replaceConfirmedIngredients Tests', () {
    test('replaces ingredients in a single write, preserves settings, deduplicates & validates',
        () async {
      final storage = _FlakyStorage();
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
      await notifier.toggleDietaryRestriction('contains_nuts');
      final writesBefore = storage.writeCount;

      await notifier.replaceConfirmedIngredients(
        const [
          KitchenIngredient(
            canonicalId: 'ing_minced_pork',
            nameTh: 'หมูสับ',
            userConfirmed: false, // Must be enforced to true
            portion: RoughPortion.large,
            preparationState: PreparationState.marinated,
          ),
          KitchenIngredient(
            canonicalId: 'ing_minced_pork', // Duplicate canonical ID
            nameTh: 'หมูบด',
            userConfirmed: true,
            portion: RoughPortion.large,
            preparationState: PreparationState.marinated,
          ),
          KitchenIngredient(
            canonicalId: 'ing_egg',
            nameTh: 'ไข่ไก่',
            userConfirmed: true,
            preparationState: PreparationState.canned, // Unsupported -> raw
          ),
        ],
        testCatalog,
      );

      // Exactly 1 logical storage write
      expect(storage.writeCount - writesBefore, 1);

      final profile = container.read(kitchenProfileProvider).requireValue;
      expect(profile.dietaryRestrictions, {'contains_nuts'});
      expect(profile.pantryIds, {'pan_vegetable_oil'});
      expect(profile.equipmentIds, {'eq_gas_or_induction_stove', 'eq_microwave'});
      expect(profile.ingredients.length, 2);
      expect(profile.ingredients.every((i) => i.userConfirmed), isTrue);
      expect(
        profile.ingredients.firstWhere((i) => i.canonicalId == 'ing_egg').preparationState,
        PreparationState.raw,
      );
    });

    test('preserves previous valid Riverpod state on persistence failure and allows retry',
        () async {
      final storage = _FlakyStorage();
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
      await notifier.addIngredient(testCatalog.freshIngredients.last); // egg

      // Simulate disk write failure
      storage.shouldFailWrites = true;
      await expectLater(
        () => notifier.replaceConfirmedIngredients(
          const [
            KitchenIngredient(
              canonicalId: 'ing_minced_pork',
              nameTh: 'หมูสับ',
              userConfirmed: true,
            ),
          ],
          testCatalog,
        ),
        throwsException,
      );

      // Previous valid state ("ไข่ไก่") MUST remain preserved
      final preserved = container.read(confirmedIngredientsProvider);
      expect(preserved.length, 1);
      expect(preserved.first.canonicalId, 'ing_egg');

      // Retry after storage recovers -> succeeds
      storage.shouldFailWrites = false;
      await notifier.replaceConfirmedIngredients(
        const [
          KitchenIngredient(
            canonicalId: 'ing_minced_pork',
            nameTh: 'หมูสับ',
            userConfirmed: true,
          ),
        ],
        testCatalog,
      );
      expect(container.read(confirmedIngredientsProvider).first.canonicalId, 'ing_minced_pork');
    });

    testWidgets('ManualIngredientInputScreen shows error on persistence failure and succeeds on retry',
        (WidgetTester tester) async {
      final storage = _FlakyStorage();
      final container = ProviderContainer(
        overrides: [
          recipeRepositoryProvider.overrideWithValue(_FakeRecipeRepo(testCatalog)),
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

      await tester.tap(find.widgetWithText(ActionChip, 'ไข่ไก่'));
      await tester.pumpAndSettle();

      storage.shouldFailWrites = true;
      await tester.tap(find.text('ยืนยันวัตถุดิบ (1 รายการ)'));
      await tester.pumpAndSettle();

      // Screen stays open and shows retry button
      expect(find.text('บันทึกข้อมูลไม่สำเร็จ กรุณาลองใหม่อีกครั้ง'), findsOneWidget);
      expect(find.text('ลองบันทึกอีกครั้ง (1 รายการ)'), findsOneWidget);

      // Retry succeeds
      storage.shouldFailWrites = false;
      await tester.tap(find.text('ลองบันทึกอีกครั้ง (1 รายการ)'));
      await tester.pumpAndSettle();
      expect(container.read(confirmedIngredientsProvider).length, 1);
    });
  });
}

