import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midnight_chef/core/utils/kitchen_scaler.dart';
import 'package:midnight_chef/data/repositories/local_recipe_repository.dart';
import 'package:midnight_chef/domain/models/recipe_models.dart';
import 'package:midnight_chef/domain/repositories/recipe_repository.dart';
import 'package:midnight_chef/presentation/providers/app_providers.dart';
import 'package:midnight_chef/presentation/screens/cooking_mode_screen.dart';
import 'package:midnight_chef/presentation/screens/manual_ingredient_input_screen.dart';
import 'package:midnight_chef/presentation/screens/recipe_detail_screen.dart';
import 'package:midnight_chef/presentation/screens/recipe_discovery_screen.dart';

class _FakeE2ERecipeRepo implements RecipeRepository {
  final IngredientsCatalog catalog;
  final List<Recipe> recipes;
  _FakeE2ERecipeRepo(this.catalog, this.recipes);

  @override
  Future<IngredientsCatalog> getIngredientsCatalog() async => catalog;

  @override
  Future<List<Recipe>> getAllRecipes() async => recipes;
}

void main() {
  const e2eCatalog = IngredientsCatalog(
    freshIngredients: [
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
    ],
  );

  const e2eRecipe = Recipe(
    id: 'rec_e2e_egg',
    nameTh: 'ไข่ตุ๋นไมโครเวฟ E2E',
    subtitleTh: 'ทดสอบครบทุกขั้นตอนตั้งแต่ต้นจนจบ',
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
      caloriesKcal: 220,
      proteinG: 15,
      carbsG: 3,
      fatG: 16,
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
        visualMeasurementHintTh: 'ใส่พอดีช้อน',
      ),
    ],
    tasteFixers: [
      TasteFixer(problemTh: 'จืดไป', solutionTh: 'เหยาะซีอิ๊วขาวเพิ่มเล็กน้อย'),
    ],
    steps: [
      CookingStep(
        stepNumber: 1,
        phase: 'prep',
        titleTh: 'เตรียมไข่และน้ำเปล่า',
        instructionTh: 'ตอกไข่ใส่ถ้วย เติมน้ำเปล่าและซีอิ๊วขาว',
        visualCueTh: 'ไข่ตีเข้ากันดี',
        completionConditionTh: 'ผสมเสร็จแล้ว',
      ),
      CookingStep(
        stepNumber: 2,
        phase: 'cook',
        titleTh: 'เวฟให้สุก',
        instructionTh: 'นำเข้าไมโครเวฟ 4 นาที',
        equipmentId: 'eq_microwave',
        heatControl: HeatControl(
          type: 'watt_timer',
          level: 'medium',
          watts: 600,
          guidanceTh: 'ปิดฝาแง้มไว้',
        ),
        visualCueTh: 'เนื้อไข่เด้งเนียน',
        completionConditionTh: 'ไม่มีน้ำสีขุ่นตรงกลาง',
        timerSeconds: 240,
      ),
    ],
  );

  testWidgets(
      'Phase 1.9 E2E Workflow: Discovery -> Manual Input -> Match -> Detail Scale -> Prep -> Cook -> Quick Fix -> Complete',
      (WidgetTester tester) async {
    final storage = InMemoryKeyValueStorage();
    final container = ProviderContainer(
      overrides: [
        recipeRepositoryProvider.overrideWithValue(
          _FakeE2ERecipeRepo(e2eCatalog, [e2eRecipe]),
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
        child: const MaterialApp(home: RecipeDiscoveryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Initially 0 confirmed ingredients -> Missing 1 ("ไข่ไก่")
    expect(find.text('ทำได้เลย (0)'), findsOneWidget);
    expect(find.text('ขาด 1 อย่าง (1)'), findsOneWidget);

    // 2. Open ManualIngredientInputScreen, search by alias "ไข่", select & confirm
    await tester.tap(find.text('เลือกเอง'));
    await tester.pumpAndSettle();
    expect(find.byType(ManualIngredientInputScreen), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ไข่');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'ไข่ไก่'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ยืนยันวัตถุดิบ (1 รายการ)'));
    await tester.pumpAndSettle();

    // 3. Discovery reactively updates to Ready to Cook (1)
    expect(find.text('ทำได้เลย (1)'), findsOneWidget);
    expect(find.text('ไข่ตุ๋นไมโครเวฟ E2E'), findsOneWidget);

    // 4. Open RecipeDetailScreen and scale servings to 2
    await tester.ensureVisible(find.text('ไข่ตุ๋นไมโครเวฟ E2E'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ไข่ตุ๋นไมโครเวฟ E2E'));
    await tester.pumpAndSettle();
    expect(find.byType(RecipeDetailScreen), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byIcon(Icons.add),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('440 kcal'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('440 kcal'), findsOneWidget);

    // 5. Enter CookingModeScreen (Prep Mode -> Cook Mode -> Quick Fix -> Complete)
    await tester.tap(find.textContaining('เริ่มโหมดเตรียมของ'));
    await tester.pumpAndSettle();
    expect(find.byType(CookingModeScreen), findsOneWidget);
    expect(find.text('เตรียมไข่และน้ำเปล่า'), findsOneWidget);

    await tester.tap(find.text('เตรียมครบแล้ว ➔ เริ่มทำอาหาร'));
    await tester.pumpAndSettle();
    expect(find.text('กำลังไฟไมโครเวฟ: 600W'), findsOneWidget);

    await tester.tap(find.text('แก้ปัญหาด่วน'));
    await tester.pumpAndSettle();
    expect(find.text('จืดไป'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ทำเสร็จแล้ว'));
    await tester.pumpAndSettle();
    expect(find.text('ทำอาหารเสร็จเรียบร้อย'), findsOneWidget);
  });
}

