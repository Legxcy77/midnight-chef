import 'dart:async';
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

class CookingSessionState {
  final int currentStepIndex;
  final int remainingSeconds;
  final bool isTimerRunning;
  final bool timerCompletedPrompt;

  const CookingSessionState({
    this.currentStepIndex = 0,
    this.remainingSeconds = 0,
    this.isTimerRunning = false,
    this.timerCompletedPrompt = false,
  });

  CookingSessionState copyWith({
    int? currentStepIndex,
    int? remainingSeconds,
    bool? isTimerRunning,
    bool? timerCompletedPrompt,
  }) {
    return CookingSessionState(
      currentStepIndex: currentStepIndex ?? this.currentStepIndex,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      isTimerRunning: isTimerRunning ?? this.isTimerRunning,
      timerCompletedPrompt: timerCompletedPrompt ?? this.timerCompletedPrompt,
    );
  }
}

/// Manages cooking step & timer state outside UI widget lifecycles.
class CookingSessionNotifier extends StateNotifier<CookingSessionState> {
  Timer? _timer;

  CookingSessionNotifier() : super(const CookingSessionState());

  void loadStep(int stepIndex, int? timerSeconds) {
    _timer?.cancel();
    state = CookingSessionState(
      currentStepIndex: stepIndex,
      remainingSeconds: timerSeconds ?? 0,
      isTimerRunning: false,
      timerCompletedPrompt: false,
    );
  }

  void toggleTimer(int? defaultStepSeconds) {
    if (state.isTimerRunning) {
      _timer?.cancel();
      state = state.copyWith(isTimerRunning: false);
      return;
    }
    final int startSeconds =
        state.remainingSeconds > 0 ? state.remainingSeconds : (defaultStepSeconds ?? 0);
    if (startSeconds <= 0) return;

    state = state.copyWith(
      remainingSeconds: startSeconds,
      isTimerRunning: true,
      timerCompletedPrompt: false,
    );
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (state.remainingSeconds > 1) {
        state = state.copyWith(remainingSeconds: state.remainingSeconds - 1);
      } else {
        timer.cancel();
        state = state.copyWith(
          remainingSeconds: 0,
          isTimerRunning: false,
          timerCompletedPrompt: true,
        );
      }
    });
  }

  void addOneMinute(int? defaultStepSeconds) {
    _timer?.cancel();
    state = state.copyWith(
      remainingSeconds: state.remainingSeconds + 60,
      isTimerRunning: false,
      timerCompletedPrompt: false,
    );
    toggleTimer(defaultStepSeconds);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final cookingSessionProvider =
    StateNotifierProvider.autoDispose<CookingSessionNotifier, CookingSessionState>((ref) {
  return CookingSessionNotifier();
});

