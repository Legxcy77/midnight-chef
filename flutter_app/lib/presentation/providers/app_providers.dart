import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/kitchen_scaler.dart';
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
  return LocalKitchenProfileRepository(storage: HiveKeyValueStorage());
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

/// Lightweight voice persona state ('buddy' or 'pro') synced from UserKitchenProfile
/// when available, avoiding Hive initialization in isolated cooking-mode widget tests.
final voicePersonaProvider = StateProvider<String>((ref) => 'buddy');

class KitchenProfileNotifier extends StateNotifier<AsyncValue<UserKitchenProfile>> {
  final Ref _ref;
  late final Future<void> _initFuture;

  KitchenProfileNotifier(this._ref) : super(const AsyncValue.loading()) {
    _initFuture = _init();
  }

  Future<void> ensureInitialized() => _initFuture;

  Future<void> _init() async {
    try {
      final catalog = await _ref.read(catalogProvider.future);
      final profile =
          await _ref.read(kitchenProfileRepositoryProvider).loadProfile(catalog);
      if (!mounted) return;
      _ref.read(voicePersonaProvider.notifier).state = profile.voicePersona;
      state = AsyncValue.data(profile);
    } catch (e, st) {
      if (!mounted) return;
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updateProfile(UserKitchenProfile updated) async {
    await _ref.read(kitchenProfileRepositoryProvider).saveProfile(updated);
    state = AsyncValue.data(updated);
  }

  /// Adds an ingredient using its canonical catalog entry, preventing duplicate canonical IDs.
  Future<void> addIngredient(
    FreshIngredientCatalogItem item, {
    RoughPortion portion = RoughPortion.normal,
    PreparationState? preparationState,
  }) async {
    final current = state.valueOrNull;
    if (current == null) return;

    final bool exists =
        current.ingredients.any((i) => i.canonicalId == item.id);
    if (exists) return;

    final supported = item.supportedPrepStates;
    final resolvedPrep = (preparationState != null &&
            supported.contains(preparationState))
        ? preparationState
        : (supported.isNotEmpty ? supported.first : PreparationState.raw);

    final updatedList = List<KitchenIngredient>.from(current.ingredients)
      ..add(
        KitchenIngredient(
          canonicalId: item.id,
          nameTh: item.nameTh,
          userConfirmed: true,
          preparationState: resolvedPrep,
          portion: portion,
          allergens: item.allergens,
          allergenVerified: item.allergenVerified,
          source: IngredientSource.manualSearch,
        ),
      );
    await updateProfile(current.copyWith(ingredients: updatedList));
  }

  Future<void> removeIngredient(String canonicalId) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final updatedList = current.ingredients
        .where((i) => i.canonicalId != canonicalId)
        .toList();
    await updateProfile(current.copyWith(ingredients: updatedList));
  }

  /// Upserts manually confirmed ingredients by canonical ID, preserving portions/prep states
  /// and guaranteeing no duplicate canonical IDs or unsupported preparation states.
  Future<void> upsertConfirmedIngredients(
    List<KitchenIngredient> incoming,
    IngredientsCatalog catalog,
  ) async {
    final current = state.valueOrNull;
    if (current == null) return;

    final Map<String, KitchenIngredient> byCanonicalId = {
      for (final existing in current.ingredients) existing.canonicalId: existing,
    };

    for (final raw in incoming) {
      final catalogItem = catalog.findFreshById(raw.canonicalId);
      if (catalogItem == null) continue;

      final supported = catalogItem.supportedPrepStates;
      final validPrep = supported.contains(raw.preparationState)
          ? raw.preparationState
          : (supported.isNotEmpty ? supported.first : PreparationState.raw);

      byCanonicalId[catalogItem.id] = KitchenIngredient(
        canonicalId: catalogItem.id,
        nameTh: catalogItem.nameTh,
        userConfirmed: true,
        preparationState: validPrep,
        portion: raw.portion,
        allergens: catalogItem.allergens,
        allergenVerified: catalogItem.allergenVerified,
        source: raw.source,
      );
    }

    await updateProfile(
      current.copyWith(ingredients: byCanonicalId.values.toList()),
    );
  }

  /// Replaces the entire confirmed ingredient list in a single logical storage write,
  /// preserving equipment, pantry, and dietary restrictions.
  /// If persistence fails, Riverpod state remains at the previous valid profile.
  Future<void> replaceConfirmedIngredients(
    List<KitchenIngredient> incoming,
    IngredientsCatalog catalog,
  ) async {
    final current = state.valueOrNull;
    if (current == null) {
      throw StateError('Kitchen profile is not loaded yet.');
    }

    final Map<String, KitchenIngredient> byCanonicalId = {};
    for (final raw in incoming) {
      final catalogItem = catalog.findFreshById(raw.canonicalId);
      if (catalogItem == null) continue;

      final supported = catalogItem.supportedPrepStates;
      final validPrep = supported.contains(raw.preparationState)
          ? raw.preparationState
          : (supported.isNotEmpty ? supported.first : PreparationState.raw);

      byCanonicalId[catalogItem.id] = KitchenIngredient(
        canonicalId: catalogItem.id,
        nameTh: catalogItem.nameTh,
        userConfirmed: true,
        preparationState: validPrep,
        portion: raw.portion,
        allergens: catalogItem.allergens,
        allergenVerified: catalogItem.allergenVerified,
        source: raw.source,
      );
    }

    final updated = current.copyWith(ingredients: byCanonicalId.values.toList());
    // Persist first; only update Riverpod state if storage write succeeds.
    await _ref.read(kitchenProfileRepositoryProvider).saveProfile(updated);
    state = AsyncValue.data(updated);
  }

  Future<void> setVoicePersona(String persona) async {
    _ref.read(voicePersonaProvider.notifier).state = persona;
    final current = state.valueOrNull;
    if (current == null) return;
    await updateProfile(current.copyWith(voicePersona: persona));
  }

  Future<void> completeKitchenSetup() async {
    final current = state.valueOrNull;
    if (current == null) return;
    await updateProfile(current.copyWith(hasCompletedKitchenSetup: true));
  }

  Future<void> updateIngredientPortion(
    String canonicalId,
    RoughPortion portion,
  ) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final updatedList = current.ingredients
        .map((i) =>
            i.canonicalId == canonicalId ? i.copyWith(portion: portion) : i)
        .toList();
    await updateProfile(current.copyWith(ingredients: updatedList));
  }

  Future<void> updateIngredientPrepState(
    String canonicalId,
    PreparationState prepState,
    IngredientsCatalog catalog,
  ) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final catalogItem = catalog.findFreshById(canonicalId);
    if (catalogItem != null &&
        !catalogItem.supportedPrepStates.contains(prepState)) {
      return;
    }
    final updatedList = current.ingredients
        .map((i) => i.canonicalId == canonicalId
            ? i.copyWith(preparationState: prepState)
            : i)
        .toList();
    await updateProfile(current.copyWith(ingredients: updatedList));
  }

  Future<void> toggleEquipment(String equipmentId) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final updated = Set<String>.from(current.equipmentIds);
    if (updated.contains(equipmentId)) {
      if (updated.length <= 1) return; // Require at least 1 equipment item
      updated.remove(equipmentId);
    } else {
      updated.add(equipmentId);
    }
    await updateProfile(current.copyWith(equipmentIds: updated));
  }

  Future<void> togglePantry(String pantryId) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final updated = Set<String>.from(current.pantryIds);
    if (updated.contains(pantryId)) {
      updated.remove(pantryId);
    } else {
      updated.add(pantryId);
    }
    await updateProfile(current.copyWith(pantryIds: updated));
  }

  Future<void> toggleDietaryRestriction(String restrictionId) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final updated = Set<String>.from(current.dietaryRestrictions);
    if (updated.contains(restrictionId)) {
      updated.remove(restrictionId);
    } else {
      updated.add(restrictionId);
    }
    await updateProfile(current.copyWith(dietaryRestrictions: updated));
  }
}

final confirmedIngredientsProvider = Provider<List<KitchenIngredient>>((ref) {
  final profile = ref.watch(kitchenProfileProvider).valueOrNull;
  if (profile == null) return const [];
  return profile.ingredients;
});

final filterOnePanOnlyProvider = StateProvider<bool>((ref) => false);
final filterSoloSurvivalOnlyProvider = StateProvider<bool>((ref) => false);
final filterMaxDurationMinutesProvider = StateProvider<int?>((ref) => null);
final filterLeftoverTagProvider = StateProvider<String?>((ref) => null);

/// Match results are computed strictly in the provider layer, never inside UI widgets.
final matchedRecipesProvider = Provider<AsyncValue<List<RecipeMatch>>>((ref) {
  final catalogAsync = ref.watch(catalogProvider);
  final recipesAsync = ref.watch(allRecipesProvider);
  final profileAsync = ref.watch(kitchenProfileProvider);
  final userIngredients = ref.watch(confirmedIngredientsProvider);
  final onePanOnly = ref.watch(filterOnePanOnlyProvider);
  final soloOnly = ref.watch(filterSoloSurvivalOnlyProvider);
  final maxDuration = ref.watch(filterMaxDurationMinutesProvider);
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

  var matches = RecipeMatchingService.matchAndRankRecipes(
    allRecipes: recipesAsync.requireValue,
    userIngredients: userIngredients,
    kitchenProfile: profileAsync.requireValue,
    catalog: catalogAsync.requireValue,
    filterOnePanOnly: onePanOnly,
    filterLeftoverTag: leftoverTag,
  );

  if (soloOnly) {
    matches = matches.where((m) => m.isSoloSurvival).toList();
  }
  if (maxDuration != null) {
    matches = matches
        .where((m) =>
            (m.recipe.prepTimeMinutes + m.recipe.cookTimeMinutes) <= maxDuration)
        .toList();
  }

  return AsyncValue.data(matches);
});

class CookingSessionState {
  final String? activeRecipeId;
  final int totalSteps;
  final int currentStepIndex;
  final List<int?> stepTimerSeconds;
  final DateTime? timerTargetEndAt;
  final int pausedRemainingSeconds;
  final bool isTimerRunning;
  final bool timerCompletedPrompt;
  final bool isCompleted;

  const CookingSessionState({
    this.activeRecipeId,
    this.totalSteps = 0,
    this.currentStepIndex = 0,
    this.stepTimerSeconds = const [],
    this.timerTargetEndAt,
    this.pausedRemainingSeconds = 0,
    this.isTimerRunning = false,
    this.timerCompletedPrompt = false,
    this.isCompleted = false,
  });

  int get remainingSeconds => pausedRemainingSeconds;

  int? get currentStepDefaultTimerSeconds {
    if (currentStepIndex < 0 || currentStepIndex >= stepTimerSeconds.length) {
      return null;
    }
    return stepTimerSeconds[currentStepIndex];
  }

  bool get hasConfiguredTimer =>
      (currentStepDefaultTimerSeconds ?? 0) > 0 || remainingSeconds > 0;

  CookingSessionState copyWith({
    String? activeRecipeId,
    int? totalSteps,
    int? currentStepIndex,
    List<int?>? stepTimerSeconds,
    DateTime? timerTargetEndAt,
    bool clearTargetEndAt = false,
    int? pausedRemainingSeconds,
    bool? isTimerRunning,
    bool? timerCompletedPrompt,
    bool? isCompleted,
  }) {
    return CookingSessionState(
      activeRecipeId: activeRecipeId ?? this.activeRecipeId,
      totalSteps: totalSteps ?? this.totalSteps,
      currentStepIndex: currentStepIndex ?? this.currentStepIndex,
      stepTimerSeconds: stepTimerSeconds ?? this.stepTimerSeconds,
      timerTargetEndAt:
          clearTargetEndAt ? null : (timerTargetEndAt ?? this.timerTargetEndAt),
      pausedRemainingSeconds:
          pausedRemainingSeconds ?? this.pausedRemainingSeconds,
      isTimerRunning: isTimerRunning ?? this.isTimerRunning,
      timerCompletedPrompt: timerCompletedPrompt ?? this.timerCompletedPrompt,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}

/// Authoritative controller for Cooking Mode step navigation & timestamp-based timer.
class CookingSessionNotifier extends StateNotifier<CookingSessionState> {
  final DateTime Function() _now;
  Timer? _ticker;

  CookingSessionNotifier({DateTime Function()? now})
      : _now = now ?? DateTime.now,
        super(const CookingSessionState());

  void startOrResumeSession(Recipe recipe, {bool forceReset = false}) {
    // Preserve active session if user re-opens the same uncompleted recipe.
    if (!forceReset &&
        state.activeRecipeId == recipe.id &&
        !state.isCompleted &&
        state.totalSteps == recipe.steps.length) {
      syncWithClock();
      return;
    }

    _ticker?.cancel();
    final timers = recipe.steps.map((s) => s.timerSeconds).toList();
    final int firstTimer = timers.isNotEmpty ? (timers.first ?? 0) : 0;

    state = CookingSessionState(
      activeRecipeId: recipe.id,
      totalSteps: recipe.steps.length,
      currentStepIndex: 0,
      stepTimerSeconds: timers,
      timerTargetEndAt: null,
      pausedRemainingSeconds: firstTimer,
      isTimerRunning: false,
      timerCompletedPrompt: false,
      isCompleted: recipe.steps.isEmpty,
    );
  }

  void nextStep() {
    if (state.totalSteps == 0 || state.isCompleted) return;
    if (state.currentStepIndex >= state.totalSteps - 1) {
      completeSession();
      return;
    }
    _goToStep(state.currentStepIndex + 1);
  }

  void previousStep() {
    if (state.totalSteps == 0 || state.currentStepIndex <= 0) return;
    _goToStep(state.currentStepIndex - 1);
  }

  void _goToStep(int targetIndex) {
    if (targetIndex < 0 || targetIndex >= state.totalSteps) return;
    // Predictable behavior: navigating away cancels the previous step's timer
    // and initializes the target step's configured timer.
    _ticker?.cancel();
    final int nextTimer = state.stepTimerSeconds[targetIndex] ?? 0;
    state = state.copyWith(
      currentStepIndex: targetIndex,
      clearTargetEndAt: true,
      pausedRemainingSeconds: nextTimer,
      isTimerRunning: false,
      timerCompletedPrompt: false,
      isCompleted: false,
    );
  }

  void startOrPauseTimer() {
    if (state.isTimerRunning) {
      syncWithClock();
      _ticker?.cancel();
      state = state.copyWith(
        clearTargetEndAt: true,
        isTimerRunning: false,
      );
      return;
    }

    final int startSeconds = state.pausedRemainingSeconds > 0
        ? state.pausedRemainingSeconds
        : (state.currentStepDefaultTimerSeconds ?? 0);
    if (startSeconds <= 0) return;

    final targetEnd = _now().add(Duration(seconds: startSeconds));
    state = state.copyWith(
      timerTargetEndAt: targetEnd,
      pausedRemainingSeconds: startSeconds,
      isTimerRunning: true,
      timerCompletedPrompt: false,
    );
    _ensureTicker();
  }

  void _ensureTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      syncWithClock();
    });
  }

  void syncWithClock() {
    if (!state.isTimerRunning || state.timerTargetEndAt == null) return;
    final int remainingMs =
        state.timerTargetEndAt!.difference(_now()).inMilliseconds;
    final int remainingSec =
        remainingMs <= 0 ? 0 : (remainingMs / 1000).ceil();

    if (remainingSec <= 0) {
      _ticker?.cancel();
      state = state.copyWith(
        clearTargetEndAt: true,
        pausedRemainingSeconds: 0,
        isTimerRunning: false,
        timerCompletedPrompt: true,
      );
    } else if (remainingSec != state.pausedRemainingSeconds) {
      state = state.copyWith(pausedRemainingSeconds: remainingSec);
    }
  }

  /// Extends the timer by 60 seconds without resetting to the original step duration.
  void addOneMinute() {
    if (state.isTimerRunning && state.timerTargetEndAt != null) {
      final newTarget =
          state.timerTargetEndAt!.add(const Duration(seconds: 60));
      state = state.copyWith(
        timerTargetEndAt: newTarget,
        timerCompletedPrompt: false,
      );
      syncWithClock();
      return;
    }

    state = state.copyWith(
      pausedRemainingSeconds: state.pausedRemainingSeconds + 60,
      timerCompletedPrompt: false,
    );
    startOrPauseTimer();
  }

  void resetTimer() {
    _ticker?.cancel();
    final int defaultSec = state.currentStepDefaultTimerSeconds ?? 0;
    state = state.copyWith(
      clearTargetEndAt: true,
      pausedRemainingSeconds: defaultSec,
      isTimerRunning: false,
      timerCompletedPrompt: false,
    );
  }

  /// Marks the timed activity as done without skipping unrelated cooking steps.
  void markTimerDone() {
    _ticker?.cancel();
    state = state.copyWith(
      clearTargetEndAt: true,
      pausedRemainingSeconds: 0,
      isTimerRunning: false,
      timerCompletedPrompt: false,
    );
  }

  void completeSession() {
    _ticker?.cancel();
    state = state.copyWith(
      clearTargetEndAt: true,
      isTimerRunning: false,
      timerCompletedPrompt: false,
      isCompleted: true,
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}

final cookingSessionProvider =
    StateNotifierProvider<CookingSessionNotifier, CookingSessionState>((ref) {
  return CookingSessionNotifier();
});

