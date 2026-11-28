import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:midnight_chef/data/repositories/local_recipe_repository.dart';
import 'package:midnight_chef/data/services/mock_snap_detect_service.dart';
import 'package:midnight_chef/domain/models/recipe_models.dart';
import 'package:midnight_chef/domain/repositories/recipe_repository.dart';
import 'package:midnight_chef/domain/services/snap_detect_service.dart';
import 'package:midnight_chef/domain/services/yolo_evaluation_service.dart';
import 'package:midnight_chef/presentation/providers/app_providers.dart';
import 'package:midnight_chef/presentation/screens/ingredient_confirm_screen.dart';

class _FakeRecipeRepo implements RecipeRepository {
  final IngredientsCatalog catalog;
  _FakeRecipeRepo(this.catalog);

  @override
  Future<IngredientsCatalog> getIngredientsCatalog() async => catalog;

  @override
  Future<List<Recipe>> getAllRecipes() async => const [];
}

void main() {
  const testCatalog = IngredientsCatalog(
    freshIngredients: [
      FreshIngredientCatalogItem(
        id: 'ing_minced_pork',
        yoloClassId: 0,
        yoloLabel: 'minced_pork',
        nameTh: 'หมูสับ',
        category: 'meat',
        icon: '',
        allergens: ['contains_pork'],
        allergenVerified: true,
        supportedPrepStates: [PreparationState.raw, PreparationState.marinated],
      ),
      FreshIngredientCatalogItem(
        id: 'ing_sliced_pork',
        yoloClassId: 1,
        yoloLabel: 'sliced_pork',
        nameTh: 'หมูชิ้น',
        category: 'meat',
        icon: '',
        allergens: ['contains_pork'],
        allergenVerified: true,
      ),
      FreshIngredientCatalogItem(
        id: 'ing_egg',
        yoloClassId: 3,
        yoloLabel: 'egg',
        nameTh: 'ไข่ไก่',
        category: 'egg_dairy',
        icon: '',
        allergens: ['contains_egg'],
        allergenVerified: true,
      ),
    ],
    pantryStaples: [],
    equipmentCatalog: [],
  );

  group('Phase 1.8 Snap & Detect Service & Threshold Tests', () {
    test('handles camera permission denial, model unavailable, and disposes camera', () async {
      final deniedService = MockSnapDetectService(
        simulatedError: SnapDetectErrorType.permissionDenied,
      );
      final deniedRes = await deniedService.captureAndDetect(torchEnabled: false);
      expect(deniedRes.hasError, isTrue);
      expect(deniedRes.errorType, SnapDetectErrorType.permissionDenied);
      expect(deniedService.isCameraOpen, isFalse);

      final missingModelService = MockSnapDetectService(
        simulatedError: SnapDetectErrorType.modelUnavailable,
      );
      final missingRes = await missingModelService.captureAndDetect(torchEnabled: true);
      expect(missingRes.hasError, isTrue);
      expect(missingRes.errorType, SnapDetectErrorType.modelUnavailable);
      expect(missingModelService.isCameraOpen, isFalse);
    });

    test('filters unknown YOLO classes, duplicates, and enforces 0.70 / 0.55 thresholds', () {
      final eval = YoloEvaluationService.evaluateDetections(
        rawDetections: const [
          DetectedIngredient(yoloClassId: 3, yoloLabel: 'egg', confidence: 0.90),
          DetectedIngredient(yoloClassId: 3, yoloLabel: 'egg', confidence: 0.75), // duplicate
          DetectedIngredient(yoloClassId: 0, yoloLabel: 'minced_pork', confidence: 0.60, secondBestClassId: 1),
          DetectedIngredient(yoloClassId: 999, yoloLabel: 'unknown', confidence: 0.99), // unknown class
        ],
        catalog: testCatalog,
      );

      expect(eval.highConfidenceDetections.length, 1);
      expect(eval.highConfidenceDetections.first.yoloClassId, 3);
      expect(eval.ambiguousItems.length, 1);
      expect(eval.ambiguousItems.first.primaryCanonicalId, 'ing_minced_pork');
      expect(eval.ambiguousItems.first.secondaryCanonicalId, 'ing_sliced_pork');
    });
  });

  group('Phase 1.8 Explicit Human Confirmation & Rejection Widget Tests', () {
    testWidgets('never auto-confirms high-confidence detections; supports confirm, reject & My Kitchen save',
        (WidgetTester tester) async {
      final storage = InMemoryKeyValueStorage();
      final container = ProviderContainer(
        overrides: [
          recipeRepositoryProvider.overrideWithValue(_FakeRecipeRepo(testCatalog)),
          kitchenProfileRepositoryProvider.overrideWithValue(
            LocalKitchenProfileRepository(storage: storage),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(catalogProvider.future);
      await container.read(kitchenProfileProvider.notifier).ensureInitialized();

      final mockSnap = MockSnapDetectService(
        simulatedDetections: const [
          DetectedIngredient(yoloClassId: 3, yoloLabel: 'egg', confidence: 0.95),
          DetectedIngredient(
            yoloClassId: 0,
            yoloLabel: 'minced_pork',
            confidence: 0.62,
            secondBestClassId: 1,
          ),
        ],
      );

      List<KitchenIngredient>? appliedResult;

      await tester.pumpWidget(
        MaterialApp(
          home: IngredientConfirmScreen(
            catalog: testCatalog,
            snapDetectService: mockSnap,
            initialConfirmedIngredients: const [],
            onApply: (confirmed) => appliedResult = confirmed,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Trigger Snap & Detect
      await tester.tap(find.text('ถ่ายภาพนิ่ง & ตรวจจับวัตถุดิบ'));
      await tester.pumpAndSettle();

      // High-confidence "ไข่ไก่" MUST be staged as pending, NOT confirmed (0 confirmed so far)
      expect(find.text('AI ตรวจพบวัตถุดิบ (รอคุณกดยืนยัน)'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('วัตถุดิบที่ยืนยันแล้ว (0 รายการ)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('วัตถุดิบที่ยืนยันแล้ว (0 รายการ)'), findsOneWidget);

      // Explicitly confirm "ไข่ไก่"
      final confirmEggBtn = find.byTooltip('ยืนยัน ไข่ไก่');
      await tester.ensureVisible(confirmEggBtn);
      await tester.pumpAndSettle();
      await tester.tap(confirmEggBtn);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('วัตถุดิบที่ยืนยันแล้ว (1 รายการ)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('วัตถุดิบที่ยืนยันแล้ว (1 รายการ)'), findsOneWidget);

      // Reject ambiguous pork item
      final rejectBtn = find.text('ปฏิเสธ');
      await tester.ensureVisible(rejectBtn);
      await tester.pumpAndSettle();
      await tester.tap(rejectBtn);
      await tester.pumpAndSettle();

      // Save into My Kitchen
      await tester.tap(find.textContaining('บันทึกเข้าครัว'));
      await tester.pumpAndSettle();

      expect(appliedResult, isNotNull);
      expect(appliedResult!.length, 1);
      expect(appliedResult!.first.canonicalId, 'ing_egg');
      expect(appliedResult!.first.userConfirmed, isTrue);
    });
  });
}

