import '../../domain/models/recipe_models.dart';
import '../../domain/repositories/recipe_repository.dart';
import '../datasources/local_json_datasource.dart';

class LocalRecipeRepository implements RecipeRepository {
  final LocalJsonDataSource _dataSource;

  LocalRecipeRepository(this._dataSource);

  @override
  Future<IngredientsCatalog> getIngredientsCatalog() {
    return _dataSource.loadCatalog();
  }

  @override
  Future<List<Recipe>> getAllRecipes() {
    return _dataSource.loadRecipes();
  }
}

class LocalKitchenProfileRepository implements KitchenProfileRepository {
  UserKitchenProfile? _cachedProfile;

  @override
  Future<UserKitchenProfile> loadProfile(IngredientsCatalog catalog) async {
    if (_cachedProfile != null) return _cachedProfile!;
    final defaultPantry = catalog.pantryStaples
        .where((p) => p.defaultChecked)
        .map((p) => p.id)
        .toSet();
    _cachedProfile = UserKitchenProfile(
      pantryIds: defaultPantry,
      equipmentIds: const {'eq_gas_or_induction_stove', 'eq_microwave'},
      dietaryRestrictions: const {},
      safetyDisclaimerAccepted: true,
    );
    return _cachedProfile!;
  }

  @override
  Future<void> saveProfile(UserKitchenProfile profile) async {
    _cachedProfile = profile;
  }
}

