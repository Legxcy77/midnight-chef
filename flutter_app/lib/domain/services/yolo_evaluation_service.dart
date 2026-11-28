import '../models/recipe_models.dart';
import 'snap_detect_service.dart';

class AmbiguousDetection {
  final DetectedIngredient rawDetection;
  final String primaryCanonicalId;
  final String secondaryCanonicalId;

  const AmbiguousDetection({
    required this.rawDetection,
    required this.primaryCanonicalId,
    required this.secondaryCanonicalId,
  });
}

class ScanEvaluationResult {
  /// รายการแนะนำเบื้องต้นที่ความมั่นใจสูง (ยังไม่ถือเป็น KitchenIngredient จนกว่าผู้ใช้จะกดยืนยัน)
  final List<DetectedIngredient> highConfidenceDetections;
  final List<AmbiguousDetection> ambiguousItems;
  final bool requiresManualFallback;

  const ScanEvaluationResult({
    required this.highConfidenceDetections,
    required this.ambiguousItems,
    required this.requiresManualFallback,
  });
}

class YoloEvaluationService {
  static const Map<String, String> kConfusingIngredientFallback = {
    'ing_minced_pork': 'ing_sliced_pork',
    'ing_sliced_pork': 'ing_pork_belly',
    'ing_pork_belly': 'ing_sliced_pork',
    'ing_chinese_kale': 'ing_morning_glory',
    'ing_morning_glory': 'ing_chinese_kale',
    'ing_cabbage': 'ing_chinese_kale',
    'ing_garlic': 'ing_onion',
    'ing_onion': 'ing_garlic',
    'ing_chili': 'ing_tomato',
    'ing_spring_onion': 'ing_morning_glory',
  };

  /// ประเมินผลลัพธ์ดิบจาก YOLO (ห้ามสร้าง KitchenIngredient โดยตรง ต้องให้ UI/ผู้ใช้ยืนยันก่อน)
  static ScanEvaluationResult evaluateDetections({
    required List<DetectedIngredient> rawDetections,
    required IngredientsCatalog catalog,
    SnapDetectConfig config = const SnapDetectConfig(),
  }) {
    final sorted = List<DetectedIngredient>.from(rawDetections)
      ..sort((a, b) => b.confidence.compareTo(a.confidence));

    final List<DetectedIngredient> highConfidence = [];
    final List<AmbiguousDetection> ambiguous = [];
    final Set<String> seenPrimaryIds = {};
    bool lowConfidenceSeen = false;

    for (final det in sorted) {
      final primaryCatalog = catalog.findFreshByYoloClassId(det.yoloClassId);
      if (primaryCatalog == null) continue;

      if (seenPrimaryIds.contains(primaryCatalog.id)) continue;

      if (det.confidence >= config.confirmedThreshold) {
        highConfidence.add(det);
        seenPrimaryIds.add(primaryCatalog.id);
      } else if (det.confidence >= config.fallbackThreshold) {
        final secondaryCatalog = det.secondBestClassId != null
            ? catalog.findFreshByYoloClassId(det.secondBestClassId!)
            : null;
        final secondaryId = secondaryCatalog?.id ??
            kConfusingIngredientFallback[primaryCatalog.id] ??
            'ing_sliced_pork';

        ambiguous.add(
          AmbiguousDetection(
            rawDetection: det,
            primaryCanonicalId: primaryCatalog.id,
            secondaryCanonicalId: secondaryId,
          ),
        );
        seenPrimaryIds.add(primaryCatalog.id);
      } else {
        lowConfidenceSeen = true;
      }
    }

    return ScanEvaluationResult(
      highConfidenceDetections: highConfidence,
      ambiguousItems: ambiguous,
      requiresManualFallback:
          (highConfidence.isEmpty && ambiguous.isEmpty) || lowConfidenceSeen,
    );
  }
}
