class RawYoloBox {
  final int classId;
  final int? secondBestClassId;
  final double confidence;

  const RawYoloBox({
    required this.classId,
    required this.confidence,
    this.secondBestClassId,
  });
}

class AmbiguousDetection {
  final String primaryId;
  final String secondaryId;
  final double confidence;

  const AmbiguousDetection({
    required this.primaryId,
    required this.secondaryId,
    required this.confidence,
  });
}

class ScanEvaluationResult {
  final Set<String> confirmedIngredientIds;
  final List<AmbiguousDetection> ambiguousItems;

  const ScanEvaluationResult({
    required this.confirmedIngredientIds,
    required this.ambiguousItems,
  });
}

class YoloEvaluationService {
  static const List<String> kClassIdToIngredientId = [
    'ing_minced_pork',
    'ing_sliced_pork',
    'ing_pork_belly',
    'ing_egg',
    'ing_cabbage',
    'ing_chinese_kale',
    'ing_morning_glory',
    'ing_onion',
    'ing_tomato',
    'ing_garlic',
    'ing_chili',
    'ing_spring_onion',
  ];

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

  static String mapYoloClassToIngredientId(int classId) {
    if (classId < 0 || classId >= kClassIdToIngredientId.length) {
      return 'ing_minced_pork';
    }
    return kClassIdToIngredientId[classId];
  }

  /// แยกผลลัพธ์จาก YOLO ออกเป็น Confirmed (>= 0.70), Top-2 Ambiguous (0.45 - 0.69), และ Discard (< 0.45)
  static ScanEvaluationResult evaluateDetections(List<RawYoloBox> rawBoxes) {
    final sorted = List<RawYoloBox>.from(rawBoxes)
      ..sort((a, b) => b.confidence.compareTo(a.confidence));

    final Set<String> confirmed = {};
    final List<AmbiguousDetection> ambiguous = [];
    final Set<String> seenPrimaryIds = {};

    for (final box in sorted) {
      final String primaryId = mapYoloClassToIngredientId(box.classId);

      if (confirmed.contains(primaryId) || seenPrimaryIds.contains(primaryId)) {
        continue;
      }

      if (box.confidence >= 0.70) {
        confirmed.add(primaryId);
      } else if (box.confidence >= 0.45) {
        final String secondaryId = box.secondBestClassId != null
            ? mapYoloClassToIngredientId(box.secondBestClassId!)
            : (kConfusingIngredientFallback[primaryId] ?? 'ing_minced_pork');

        ambiguous.add(
          AmbiguousDetection(
            primaryId: primaryId,
            secondaryId: secondaryId,
            confidence: box.confidence,
          ),
        );
        seenPrimaryIds.add(primaryId);
      }
    }

    return ScanEvaluationResult(
      confirmedIngredientIds: confirmed,
      ambiguousItems: ambiguous,
    );
  }
}

