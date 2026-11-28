import '../../domain/models/recipe_models.dart';
import '../../domain/services/snap_detect_service.dart';

/// Mock implementation ของ Snap & Detect Lifecycle สำหรับทดสอบบน Emulator/ก่อนเสียบโมเดล TFLite จริง
/// บังคับลำดับ: openCamera -> captureStillImage -> disposeCamera ทันที -> preprocess -> singleInference -> disposeBuffers
class MockSnapDetectService implements SnapDetectService {
  bool _cameraOpen = false;

  @override
  Future<SnapDetectResult> captureAndDetect({
    required bool torchEnabled,
    SnapDetectConfig config = const SnapDetectConfig(),
  }) async {
    List<int>? tempImageBuffer;
    try {
      // 1. Open camera session (with torch toggle support)
      _cameraOpen = true;

      // 2. Capture still image (no continuous streaming)
      tempImageBuffer = List<int>.filled(64, 1);

      // 3. Dispose camera IMMEDIATELY after capture to prevent overheating/battery drain
      _cameraOpen = false;

      // 4. Preprocess & downsample after camera disposal
      final int processedLength = tempImageBuffer.length;
      if (processedLength == 0) {
        return const SnapDetectResult(
          detections: [],
          isEmpty: true,
          lowConfidenceFallbackTriggered: true,
        );
      }

      // 5. Run single inference (never continuous)
      const detections = [
        DetectedIngredient(
          yoloClassId: 3,
          yoloLabel: 'egg',
          confidence: 0.92,
          isFoodSafetyVerified: false,
        ),
        DetectedIngredient(
          yoloClassId: 9,
          yoloLabel: 'garlic',
          confidence: 0.84,
          isFoodSafetyVerified: false,
        ),
        DetectedIngredient(
          yoloClassId: 0,
          yoloLabel: 'minced_pork',
          confidence: 0.60,
          secondBestClassId: 1,
          isFoodSafetyVerified: false,
        ),
      ];

      final bool hasLowConf = detections.any(
        (d) => d.confidence < config.fallbackThreshold,
      );

      return SnapDetectResult(
        detections: detections,
        isEmpty: detections.isEmpty,
        lowConfidenceFallbackTriggered: hasLowConf,
      );
    } finally {
      // 6. Always dispose camera & temporary buffers
      _cameraOpen = false;
      tempImageBuffer = null;
    }
  }

  bool get isCameraOpen => _cameraOpen;
}

