import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/datasources/local_json_datasource.dart';
import '../../data/repositories/local_recipe_repository.dart';
import '../../data/services/mock_snap_detect_service.dart';
import '../../domain/models/recipe_models.dart';
import '../../domain/repositories/recipe_repository.dart';
import '../../domain/services/recipe_matching_service.dart';
import '../../domain/services/snap_detect_service.dart';

final recipeRepositoryProvider = Provider<RecipeRepository>((ref) {
  return LocalRecipeRepository(LocalJsonDataSource());
});

final kitchenProfileRepositoryProvider = Provider<KitchenProfileRepository>((ref) {
  return LocalKitchenProfileRepository();
});

final snapDetectServiceProvider = Provider<SnapDetectService>((ref) {
  return MockSnapDetectService();
});

final catalogProvider = FutureProvider<IngredientsCatalog>((ref) async {
  return ref.read(recipeRepositoryProvider).getIngredientsCatalog();
});

final allRecipesProvider = FutureProvider<List<Recipe>>((ref) async {
  return ref.read(recipeRepositoryProvider).getAllRecipes();
});

final kitchenProfileProvider =
    StateNotifierProvider<KitchenProfileNotifier, AsyncValue<UserKitchenProfile>>((ref) {
  return KitchenProfileNotifier(ref);
});

class KitchenProfileNotifier extends StateNotifier<AsyncValue<UserKitchenProfile>> {
  final Ref _ref;

  KitchenProfileNotifier(this._ref) : super(const AsyncValue.loading()) {
    _init();
  }

  Future<void> _init() async {
    try {
      final catalog = await _ref.read(catalogProvider.future);
      final profile = await _ref.read(kitchenProfileRepositoryProvider).loadProfile(catalog);
      state = AsyncValue.data(profile);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updateProfile(UserKitchenProfile updated) async {
    await _ref.read(kitchenProfileRepositoryProvider).saveProfile(updated);
    state = AsyncValue.data(updated);
  }
}

final confirmedIngredientsProvider =
    StateProvider<List<KitchenIngredient>>((ref) {
  return const [
    KitchenIngredient(
      canonicalId: 'ing_minced_pork',
      nameTh: 'หมูสับ',
      userConfirmed: true,
      source: IngredientSource.quickTap,
    ),
    KitchenIngredient(
      canonicalId: 'ing_egg',
      nameTh: 'ไข่ไก่',
      userConfirmed: true,
      source: IngredientSource.quickTap,
    ),
    KitchenIngredient(
      canonicalId: 'ing_garlic',
      nameTh: 'กระเทียม',
      userConfirmed: true,
      source: IngredientSource.quickTap,
    ),
  ];
});

final filterOnePanOnlyProvider = StateProvider<bool>((ref) => false);
final filterLeftoverTagProvider = StateProvider<String?>((ref) => null);

/// Match results are computed strictly in the provider layer, never inside UI widgets.
final matchedRecipesProvider = Provider<AsyncValue<List<RecipeMatch>>>((ref) {
  final catalogAsync = ref.watch(catalogProvider);
  final recipesAsync = ref.watch(allRecipesProvider);
  final profileAsync = ref.watch(kitchenProfileProvider);
  final userIngredients = ref.watch(confirmedIngredientsProvider);
  final onePanOnly = ref.watch(filterOnePanOnlyProvider);
  final leftoverTag = ref.watch(filterLeftoverTagProvider);

  if (catalogAsync.isLoading || recipesAsync.isLoading || profileAsync.isLoading) {
    return const AsyncValue.loading();
  }
  if (catalogAsync.hasError) {
    return AsyncValue.error(catalogAsync.error!, catalogAsync.stackTrace!);
  }
  if (recipesAsync.hasError) {
    return AsyncValue.error(recipesAsync.error!, recipesAsync.stackTrace!);
  }
  if (profileAsync.hasError) {
    return AsyncValue.error(profileAsync.error!, profileAsync.stackTrace!);
  }

  final matches = RecipeMatchingService.matchAndRankRecipes(
    allRecipes: recipesAsync.requireValue,
    userIngredients: userIngredients,
    kitchenProfile: profileAsync.requireValue,
    catalog: catalogAsync.requireValue,
    filterOnePanOnly: onePanOnly,
    filterLeftoverTag: leftoverTag,
  );
  return AsyncValue.data(matches);
});
