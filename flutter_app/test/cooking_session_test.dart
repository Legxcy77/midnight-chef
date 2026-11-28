import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midnight_chef/core/utils/kitchen_scaler.dart';
import 'package:midnight_chef/domain/models/recipe_models.dart';
import 'package:midnight_chef/presentation/providers/app_providers.dart';
import 'package:midnight_chef/presentation/screens/cooking_mode_screen.dart';

Recipe _buildTestRecipe({
  String id = 'rec_phase12',
  List<CookingStep>? steps,
}) {
  return Recipe(
    id: id,
    nameTh: 'ข้าวผัดหมูสับทดสอบ',
    subtitleTh: 'สำหรับทดสอบ Phase 1.2',
    prepTimeMinutes: 2,
    cookTimeMinutes: 3,
    baseServings: 1,
    isOnePan: true,
    requiredEquipment: const ['eq_gas_or_induction_stove'],
    requiredCapabilities: const ['stir_fry'],
    nutritionPerServing: const NutritionPerServing(
      caloriesKcal: 500,
      proteinG: 20,
      carbsG: 55,
      fatG: 20,
    ),
    coreIngredients: const [],
    pantryIngredients: const [],
    tasteFixers: const [
      TasteFixer(
        problemTh: 'เค็มไป',
        solutionTh: 'เติมข้าวสวยเพิ่ม',
      ),
    ],
    steps: steps ??
        const [
          CookingStep(
            stepNumber: 1,
            phase: 'prep',
            titleTh: 'เตรียมของก่อนเปิดเตา',
            instructionTh: 'สับกระเทียม',
            visualCueTh: 'กระเทียมสับละเอียด',
            timerSeconds: null,
          ),
          CookingStep(
            stepNumber: 2,
            phase: 'cook',
            titleTh: 'ผัดหมูให้สุก',
            instructionTh: 'ผัดหมูในกระทะ',
            heatControl: HeatControl(
              type: 'qualitative_stove',
              level: 'medium',
              guidanceTh: 'ไฟกลาง',
            ),
            visualCueTh: 'หมูเปลี่ยนเป็นสีขาว',
            completionConditionTh: 'หมูสุกทั่ว',
            timerSeconds: 90,
          ),
        ],
  );
}

void main() {
  group('Phase 1.2 CookingSessionNotifier Tests', () {
    test('initializes, preserves same recipe, and resets on different recipe', () {
      DateTime fakeNow = DateTime(2026, 11, 28, 23, 0, 0);
      final notifier = CookingSessionNotifier(now: () => fakeNow);
      addTearDown(notifier.dispose);

      final recipeA = _buildTestRecipe(id: 'rec_A');
      final recipeB = _buildTestRecipe(id: 'rec_B');

      notifier.startOrResumeSession(recipeA);
      expect(notifier.state.activeRecipeId, 'rec_A');
      expect(notifier.state.currentStepIndex, 0);
      expect(notifier.state.totalSteps, 2);
      expect(notifier.state.isCompleted, isFalse);

      // Advance to step 2 (timed 90s)
      notifier.nextStep();
      expect(notifier.state.currentStepIndex, 1);
      expect(notifier.state.remainingSeconds, 90);

      // Re-entering the same recipe must NOT reset active session
      notifier.startOrResumeSession(recipeA);
      expect(notifier.state.currentStepIndex, 1);

      // Entering a different recipe MUST reset session
      notifier.startOrResumeSession(recipeB);
      expect(notifier.state.activeRecipeId, 'rec_B');
      expect(notifier.state.currentStepIndex, 0);
    });

    test('handles empty steps safely without out-of-range error', () {
      final notifier = CookingSessionNotifier();
      addTearDown(notifier.dispose);

      final emptyRecipe = _buildTestRecipe(id: 'rec_empty', steps: const []);
      notifier.startOrResumeSession(emptyRecipe);

      expect(notifier.state.totalSteps, 0);
      expect(notifier.state.isCompleted, isTrue);
      notifier.nextStep();
      notifier.previousStep();
      expect(notifier.state.currentStepIndex, 0);
    });

    test('timestamp-based timer completes deterministically, extends +1 min, and marks Done', () {
      DateTime fakeNow = DateTime(2026, 11, 28, 23, 0, 0);
      final notifier = CookingSessionNotifier(now: () => fakeNow);
      addTearDown(notifier.dispose);

      final recipe = _buildTestRecipe();
      notifier.startOrResumeSession(recipe);
      notifier.nextStep(); // step 2 has 90s timer

      notifier.startOrPauseTimer();
      expect(notifier.state.isTimerRunning, isTrue);
      expect(notifier.state.remainingSeconds, 90);

      // Simulate 30 seconds elapsed (e.g., app backgrounded & resumed)
      fakeNow = fakeNow.add(const Duration(seconds: 30));
      notifier.syncWithClock();
      expect(notifier.state.remainingSeconds, 60);

      // +1 minute extends active timer (60 + 60 = 120s), does NOT reset to 90s
      notifier.addOneMinute();
      expect(notifier.state.isTimerRunning, isTrue);
      expect(notifier.state.remainingSeconds, 120);

      // Advance past target -> timer completes
      fakeNow = fakeNow.add(const Duration(seconds: 120));
      notifier.syncWithClock();
      expect(notifier.state.isTimerRunning, isFalse);
      expect(notifier.state.remainingSeconds, 0);
      expect(notifier.state.timerCompletedPrompt, isTrue);

      // +1 minute when at 00:00 starts a fresh 60s extension
      notifier.addOneMinute();
      expect(notifier.state.isTimerRunning, isTrue);
      expect(notifier.state.remainingSeconds, 60);

      // Done marks timer completed without skipping step
      notifier.markTimerDone();
      expect(notifier.state.isTimerRunning, isFalse);
      expect(notifier.state.remainingSeconds, 0);
      expect(notifier.state.currentStepIndex, 1);

      // Next step on last step completes the session
      notifier.nextStep();
      expect(notifier.state.isCompleted, isTrue);
    });
  });

  group('Phase 1.2 CookingModeScreen Widget Tests', () {
    testWidgets('integrates with cookingSessionProvider, preserves Quick Fix & rebuilds',
        (WidgetTester tester) async {
      final recipe = _buildTestRecipe();

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: CookingModeScreen(
              recipe: recipe,
              servings: 1,
              allRecipes: [recipe],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Step 1 (Prep Mode, untimed -> no timer controls)
      expect(find.text('เตรียมของก่อนเปิดเตา'), findsOneWidget);
      expect(find.text('เริ่มจับเวลา'), findsNothing);

      // Navigate to Step 2 (Cooking Mode, 01:30 timer)
      await tester.tap(find.text('เตรียมครบแล้ว ➔ เริ่มทำอาหาร'));
      await tester.pumpAndSettle();
      expect(find.text('ผัดหมูให้สุก'), findsOneWidget);
      expect(find.text('01:30'), findsOneWidget);

      // Open & close Quick Fix drawer -> step state must remain preserved
      await tester.tap(find.text('แก้ปัญหาด่วน'));
      await tester.pumpAndSettle();
      expect(find.text('เค็มไป'), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('ผัดหมูให้สุก'), findsOneWidget);
      expect(find.text('01:30'), findsOneWidget);

      // Finish last step -> completion dialog appears
      await tester.tap(find.text('ทำเสร็จแล้ว'));
      await tester.pumpAndSettle();
      expect(find.text('ทำอาหารเสร็จเรียบร้อย'), findsOneWidget);
    });
  });
}

