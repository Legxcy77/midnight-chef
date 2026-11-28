import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midnight_chef/core/utils/kitchen_scaler.dart';
import 'package:midnight_chef/domain/models/recipe_models.dart';
import 'package:midnight_chef/presentation/providers/app_providers.dart';
import 'package:midnight_chef/presentation/screens/cooking_mode_screen.dart';

Recipe _buildPhase17Recipe() {
  return const Recipe(
    id: 'rec_phase17',
    nameTh: 'ทดสอบ Prep & Dual-Heat',
    subtitleTh: 'ทดสอบครบทั้ง 3 รูปแบบความร้อน',
    prepTimeMinutes: 2,
    cookTimeMinutes: 10,
    baseServings: 1,
    isOnePan: true,
    requiredEquipment: ['eq_gas_or_induction_stove', 'eq_air_fryer', 'eq_microwave'],
    requiredCapabilities: ['stir_fry', 'air_fry', 'microwave_steam'],
    nutritionPerServing: NutritionPerServing(
      caloriesKcal: 350,
      proteinG: 20,
      carbsG: 20,
      fatG: 18,
    ),
    coreIngredients: [],
    pantryIngredients: [],
    tasteFixers: [
      TasteFixer(
        problemTh: 'กระทะร้อนเกินไป',
        solutionTh: 'ลดไฟลงเป็น Low ทันที',
      ),
    ],
    steps: [
      CookingStep(
        stepNumber: 1,
        phase: 'prep',
        titleTh: 'เตรียมวัตถุดิบก่อนเปิดเตา',
        instructionTh: 'ล้างและหั่นผักให้เรียบร้อย',
        visualCueTh: 'ผักหั่นขนาดเท่ากัน',
        completionConditionTh: 'เตรียมผักครบ',
        warningTipTh: 'อย่าเพิ่งเปิดเตาจนกว่าจะเตรียมครบ',
        timerSeconds: null,
      ),
      CookingStep(
        stepNumber: 2,
        phase: 'cook',
        titleTh: 'ผัดด้วยเตาแก๊ส',
        instructionTh: 'ผัดหมูในกระทะ',
        equipmentId: 'eq_gas_or_induction_stove',
        heatControl: HeatControl(
          type: 'qualitative_stove',
          level: 'medium',
          guidanceTh: 'บิดลูกบิดมาที่ครึ่งทาง',
        ),
        visualCueTh: 'หมูเปลี่ยนเป็นสีขาว',
        completionConditionTh: 'หมูสุกทั่ว',
        timerSeconds: 60,
      ),
      CookingStep(
        stepNumber: 3,
        phase: 'cook',
        titleTh: 'อบในหม้อทอดไร้น้ำมัน',
        instructionTh: 'อบต่อให้กรอบ',
        equipmentId: 'eq_air_fryer',
        heatControl: HeatControl(
          type: 'celsius_timer',
          level: '180C',
          celsius: 180,
          guidanceTh: 'ตั้งอุณหภูมิ 180°C',
        ),
        visualCueTh: 'ขอบเหลืองทอง',
        completionConditionTh: 'กรอบทั่วชิ้น',
        timerSeconds: 120,
      ),
      CookingStep(
        stepNumber: 4,
        phase: 'cook',
        titleTh: 'อุ่นในไมโครเวฟ',
        instructionTh: 'เวฟไฟกลาง',
        equipmentId: 'eq_microwave',
        heatControl: HeatControl(
          type: 'watt_timer',
          level: 'medium',
          watts: 600,
          guidanceTh: 'ปิดฝาแง้มไว้',
        ),
        visualCueTh: 'ร้อนระอุทั่วถ้วย',
        completionConditionTh: 'สุกเนียน',
        timerSeconds: 60,
      ),
    ],
  );
}

void main() {
  testWidgets(
      'Phase 1.7: Prep Mode -> Cooking Mode transition, all 3 HeatControl types, Quick Fix & session continuity',
      (WidgetTester tester) async {
    final recipe = _buildPhase17Recipe();
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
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

    // 1. Prep Mode displays warning tip & transition button
    expect(find.textContaining('PREP MODE'), findsOneWidget);
    expect(find.text('อย่าเพิ่งเปิดเตาจนกว่าจะเตรียมครบ'), findsOneWidget);
    expect(find.text('เตรียมครบแล้ว ➔ เริ่มทำอาหาร'), findsOneWidget);

    // 2. Transition to Cook step 1 (qualitative_stove)
    await tester.tap(find.text('เตรียมครบแล้ว ➔ เริ่มทำอาหาร'));
    await tester.pumpAndSettle();
    expect(find.textContaining('COOKING MODE'), findsOneWidget);
    expect(find.text('ระดับไฟเตา: ไฟกลาง (Medium)'), findsOneWidget);

    // Open & close Quick Fix -> session stays at step index 1
    await tester.tap(find.text('แก้ปัญหาด่วน'));
    await tester.pumpAndSettle();
    expect(find.text('กระทะร้อนเกินไป'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(container.read(cookingSessionProvider).currentStepIndex, 1);

    // 3. Next -> celsius_timer (180°C)
    await tester.tap(find.text('ขั้นตอนถัดไป'));
    await tester.pumpAndSettle();
    expect(find.text('ตั้งอุณหภูมิ: 180°C'), findsOneWidget);

    // 4. Next -> watt_timer (600W)
    await tester.tap(find.text('ขั้นตอนถัดไป'));
    await tester.pumpAndSettle();
    expect(find.text('กำลังไฟไมโครเวฟ: 600W'), findsOneWidget);

    // 5. Complete recipe
    await tester.tap(find.text('ทำเสร็จแล้ว'));
    await tester.pumpAndSettle();
    expect(find.text('ทำอาหารเสร็จเรียบร้อย'), findsOneWidget);
  });
}

