import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midnight_chef/data/repositories/local_recipe_repository.dart';
import 'package:midnight_chef/domain/models/recipe_models.dart';
import 'package:midnight_chef/domain/repositories/recipe_repository.dart';
import 'package:midnight_chef/presentation/providers/app_providers.dart';
import 'package:midnight_chef/presentation/screens/load_screen.dart';
import 'package:midnight_chef/presentation/screens/my_kitchen_screen.dart';
import 'package:midnight_chef/presentation/screens/recipe_discovery_screen.dart';

class _FakeRecipeRepo implements RecipeRepository {
  @override
  Future<IngredientsCatalog> getIngredientsCatalog() async =>
      const IngredientsCatalog(
        freshIngredients: [],
        pantryStaples: [],
        equipmentCatalog: [],
        dietaryBlacklistCatalog: [],
      );

  @override
  Future<List<Recipe>> getAllRecipes() async => const [];
}

void main() {
  testWidgets('LoadScreen renders editorial Thai lockup and routes first-time user to MyKitchenScreen',
      (WidgetTester tester) async {
    final storage = InMemoryKeyValueStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          recipeRepositoryProvider.overrideWithValue(_FakeRecipeRepo()),
          kitchenProfileRepositoryProvider.overrideWithValue(
            LocalKitchenProfileRepository(storage: storage),
          ),
        ],
        child: const MaterialApp(home: LoadScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ทำกินเอง'), findsOneWidget);
    expect(find.text('เริ่มต้นใช้งาน'), findsOneWidget);

    await tester.tap(find.text('เริ่มต้นใช้งาน'));
    await tester.pumpAndSettle();

    expect(find.byType(MyKitchenScreen), findsOneWidget);
  });

  testWidgets('LoadScreen routes returning user directly to RecipeDiscoveryScreen',
      (WidgetTester tester) async {
    final storage = InMemoryKeyValueStorage();
    final repo = LocalKitchenProfileRepository(storage: storage);
    await repo.saveProfile(
      const UserKitchenProfile(
        pantryIds: {},
        equipmentIds: {},
        hasCompletedKitchenSetup: true,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          recipeRepositoryProvider.overrideWithValue(_FakeRecipeRepo()),
          kitchenProfileRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: LoadScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('เริ่มต้นใช้งาน'));
    await tester.pumpAndSettle();

    expect(find.byType(RecipeDiscoveryScreen), findsOneWidget);
  });
}
