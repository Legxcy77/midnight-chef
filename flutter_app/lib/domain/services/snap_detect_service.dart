import '../models/recipe_models.dart';

class SnapDetectConfig {
  final double confirmedThreshold;
  final double fallbackThreshold;
  final int maxDimensionPx;

  const SnapDetectConfig({
    this.confirmedThreshold = 0.70,
    this.fallbackThreshold = 0.55,
    this.maxDimensionPx = 640,
  });
}

class SnapDetectResult {
  final List<DetectedIngredient> detections;
  final bool isEmpty;
  final bool lowConfidenceFallbackTriggered;

  const SnapDetectResult({
    required this.detections,
    required this.isEmpty,
    required this.lowConfidenceFallbackTriggered,
  });
}

/// สัญญาควบคุมวงจรชีวิตกล้องแบบ Snap & Detect:
/// 1. openCamera(torchEnabled)
/// 2. captureStillImage() -> ทันทีที่ถ่ายสำเร็จต้อง disposeCamera() เพื่อกันเครื่องร้อนและแบตหมด
/// 3. preprocessAndDownsample() -> รันหลังปิดกล้องแล้วเท่านั้น
/// 4. runSingleInference() -> รัน 1 ครั้ง ไม่ใช้ Continuous Streaming
/// 5. disposeBuffers() -> ล้าง Buffer ชั่วคราวเสมอใน finally
abstract interface class SnapDetectService {
  Future<SnapDetectResult> captureAndDetect({
    required bool torchEnabled,
    SnapDetectConfig config = const SnapDetectConfig(),
  });
}

