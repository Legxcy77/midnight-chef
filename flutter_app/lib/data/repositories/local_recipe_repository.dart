import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import '../../domain/models/recipe_models.dart';
import '../../domain/repositories/recipe_repository.dart';
import '../datasources/local_json_datasource.dart';

abstract interface class KeyValueStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class HiveKeyValueStorage implements KeyValueStorage {
  static const String _boxName = 'midnight_chef_kitchen';

  Future<Box<String>> _openBox() async {
    if (Hive.isBoxOpen(_boxName)) {
      return Hive.box<String>(_boxName);
    }
    return Hive.openBox<String>(_boxName);
  }

  @override
  Future<String?> read(String key) async {
    final box = await _openBox();
    return box.get(key);
  }

  @override
  Future<void> write(String key, String value) async {
    final box = await _openBox();
    await box.put(key, value);
  }

  @override
  Future<void> delete(String key) async {
    final box = await _openBox();
    await box.delete(key);
  }
}

class InMemoryKeyValueStorage implements KeyValueStorage {
  final Map<String, String> _store = {};

  @override
  Future<String?> read(String key) async => _store[key];

  @override
  Future<void> write(String key, String value) async => _store[key] = value;

  @override
  Future<void> delete(String key) async => _store.remove(key);
}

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
  static const String _profileStorageKey = 'user_kitchen_profile_v1';
  final KeyValueStorage _storage;

  LocalKitchenProfileRepository({KeyValueStorage? storage})
      : _storage = storage ?? InMemoryKeyValueStorage();

  @override
  Future<UserKitchenProfile> loadProfile(IngredientsCatalog catalog) async {
    final raw = await _storage.read(_profileStorageKey);
    if (raw != null && raw.isNotEmpty) {
      final decoded = json.decode(raw) as Map<String, dynamic>;
      return UserKitchenProfile.fromJson(decoded);
    }

    final defaultPantry = catalog.pantryStaples
        .where((p) => p.defaultChecked)
        .map((p) => p.id)
        .toSet();
    final initial = UserKitchenProfile(
      ingredients: const [],
      pantryIds: defaultPantry,
      equipmentIds: const {'eq_gas_or_induction_stove', 'eq_microwave'},
      dietaryRestrictions: const {},
      safetyDisclaimerAccepted: true,
    );
    await saveProfile(initial);
    return initial;
  }

  @override
  Future<void> saveProfile(UserKitchenProfile profile) async {
    final encoded = json.encode(profile.toJson());
    await _storage.write(_profileStorageKey, encoded);
  }
}
