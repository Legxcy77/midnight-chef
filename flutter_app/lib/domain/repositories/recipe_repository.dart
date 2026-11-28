import '../models/recipe_models.dart';

abstract interface class RecipeRepository {
  Future<IngredientsCatalog> getIngredientsCatalog();
  Future<List<Recipe>> getAllRecipes();
}

abstract interface class KitchenProfileRepository {
  Future<UserKitchenProfile> loadProfile(IngredientsCatalog catalog);
  Future<void> saveProfile(UserKitchenProfile profile);
}

