import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import '../../domain/models/recipe_models.dart';

class LocalJsonDataSource {
  static const String _catalogAssetPath = 'assets/data/ingredients_catalog.json';
  static const String _recipesAssetPath = 'assets/data/recipes_seed.json';

  Future<IngredientsCatalog> loadCatalog() async {
    final String raw = await rootBundle.loadString(_catalogAssetPath);
    final Map<String, dynamic> data = json.decode(raw) as Map<String, dynamic>;
    return IngredientsCatalog.fromJson(data);
  }

  Future<List<Recipe>> loadRecipes() async {
    final String raw = await rootBundle.loadString(_recipesAssetPath);
    final Map<String, dynamic> data = json.decode(raw) as Map<String, dynamic>;
    final List<dynamic> list = data['recipes'] as List<dynamic>;
    return list
        .map((item) => Recipe.fromJson(item as Map<String, dynamic>))
        .toList();
  }
}

