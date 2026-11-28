import '../../domain/models/recipe_models.dart';
import '../../domain/services/snap_detect_service.dart';

/// Mock implementation ของ Snap & Detect Lifecycle สำหรับทดสอบบน Emulator/ก่อนเสียบโมเดล TFLite จริง
/// บังคับลำดับ: openCamera -> captureStillImage -> disposeCamera ทันที -> preprocess -> singleInference -> disposeBuffers
class MockSnapDetectService implements SnapDetectService {
  bool _cameraOpen = false;
  final SnapDetectErrorType? simulatedError;
  final List<DetectedIngredient>? simulatedDetections;

  MockSnapDetectService({
    this.simulatedError,
    this.simulatedDetections,
  });

  @override
  Future<SnapDetectResult> captureAndDetect({
    required bool torchEnabled,
    SnapDetectConfig config = const SnapDetectConfig(),
  }) async {
    List<int>? tempImageBuffer;
    try {
      if (simulatedError == SnapDetectErrorType.permissionDenied) {
        return SnapDetectResult.failure(
          errorType: SnapDetectErrorType.permissionDenied,
          errorMessageTh: 'ไม่ได้รับอนุญาตให้เข้าถึงกล้อง กรุณาเปิดสิทธิ์กล้องหรือเลือกวัตถุดิบเอง',
        );
      }
      if (simulatedError == SnapDetectErrorType.cameraUnavailable) {
        return SnapDetectResult.failure(
          errorType: SnapDetectErrorType.cameraUnavailable,
          errorMessageTh: 'ไม่พบกล้องที่พร้อมใช้งานบนอุปกรณ์นี้',
        );
      }

      // 1. Open camera session (with torch toggle support)
      _cameraOpen = true;

      if (simulatedError == SnapDetectErrorType.captureFailed) {
        return SnapDetectResult.failure(
          errorType: SnapDetectErrorType.captureFailed,
          errorMessageTh: 'ถ่ายภาพไม่สำเร็จ กรุณาลองใหม่อีกครั้ง',
        );
      }

      // 2. Capture still image (no continuous streaming)
      tempImageBuffer = List<int>.filled(64, 1);

      // 3. Dispose camera IMMEDIATELY after capture to prevent overheating/battery drain
      _cameraOpen = false;

      if (simulatedError == SnapDetectErrorType.invalidImage ||
          tempImageBuffer.isEmpty) {
        return SnapDetectResult.failure(
          errorType: SnapDetectErrorType.invalidImage,
          errorMessageTh: 'ไฟล์ภาพไม่สมบูรณ์ กรุณาถ่ายภาพใหม่',
        );
      }
      if (simulatedError == SnapDetectErrorType.modelUnavailable) {
        return SnapDetectResult.failure(
          errorType: SnapDetectErrorType.modelUnavailable,
          errorMessageTh: 'ยังไม่มีไฟล์โมเดล YOLO (.tflite) ในเครื่อง สามารถใช้วิธีเลือกวัตถุดิบเองแทนได้',
        );
      }
      if (simulatedError == SnapDetectErrorType.inferenceFailed) {
        return SnapDetectResult.failure(
          errorType: SnapDetectErrorType.inferenceFailed,
          errorMessageTh: 'ประมวลผลภาพไม่สำเร็จ กรุณาลองใหม่หรือเลือกวัตถุดิบเอง',
        );
      }

      // 4. Run single inference (never continuous)
      final detections = simulatedDetections ??
          const [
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
        lowConfidenceFallbackTriggered: hasLowConf || detections.isEmpty,
      );
    } finally {
      // 5. Always dispose camera & temporary buffers
      _cameraOpen = false;
      tempImageBuffer = null;
    }
  }

  bool get isCameraOpen => _cameraOpen;
}
