# MidnightChef v2.0 — YOLO11n TFLite Model Compatibility Contract

เอกสารกำหนดสเปกและข้อตกลงทางเทคนิค (Model Contract) ระหว่าง **Python Training/Export Pipeline (`ml_pipeline/`)** และ **Flutter On-Device Inference (`flutter_app/`)**

> **Important:** ปัจจุบันไฟล์โมเดล `yolo11n_ingredients_fp16.tflite` ยังไม่ได้ถูกเทรนและ Export จาก Google Colab (`ml_pipeline/notebooks/02_train_yolo11n_colab.ipynb`) จึงยังไม่มีไฟล์โมเดลจริงใน `flutter_app/assets/ml/` และ **ห้ามสร้างไฟล์ `.tflite` ปลอม**

---

## 1. Model Artifact & Export Configuration
- **Target Filename:** `flutter_app/assets/ml/yolo11n_ingredients_fp16.tflite`
- **Labels File:** `flutter_app/assets/ml/labels.txt` (12 คลาส เรียงลำดับตรงกับ `thai_ingredients_12.yaml` และ `ingredients_catalog.json` v2.0.0)
- **Export Command (Ultralytics):**
  ```python
  best_model.export(format="tflite", half=True, imgsz=640, nms=True)
  ```

---

## 2. Input & Output Tensor Contract

| Parameter | Specification | Notes |
| :--- | :--- | :--- |
| **Input Dimensions** | `640 x 640` (`[1, 640, 640, 3]` NHWC) | Letterbox / Resize ก่อนป้อนเข้า Interpreter |
| **Input Tensor Type** | `float32` (หรือตรวจสอบ `inputTensor.type` จากโมเดลจริงหลัง Export) | แม้ใช้ `half=True` (FP16 weights) Ultralytics TFLite มักรับ Input/Output เป็น `float32` — **ต้องตรวจซ้ำด้วย `interpreter.getInputTensor(0)` หลัง Export จริง** |
| **Input Color Ordering** | `RGB` | แปลงจาก YUV/BGRA ของกล้องเป็น RGB |
| **Input Normalization** | `[0.0, 1.0]` (`pixel / 255.0`) | มาตรฐาน Ultralytics YOLO |
| **NMS Requirement** | `nms=True` (In-graph NMS) | เมื่อ Export ด้วย `nms=True` ผลลัพธ์จะผ่าน NMS ในกราฟแล้ว แต่ต้องตรวจสอบ Shape จริง (เช่น `[1, max_det, 6]` = `[x1, y1, x2, y2, conf, class_id]`) ก่อนเขียน `TfliteSnapDetectService` |
| **Class Ordering** | `0..11` ตาม `labels.txt` | `0: minced_pork`, `1: sliced_pork`, `2: pork_belly`, `3: egg`, `4: cabbage`, `5: chinese_kale`, `6: morning_glory`, `7: onion`, `8: tomato`, `9: garlic`, `10: chili`, `11: spring_onion` |
| **Confidence Thresholds** | `confirmedThreshold = 0.70`, `fallbackThreshold = 0.55` | ควบคุมผ่าน `SnapDetectConfig` ใน `snap_detect_service.dart` — ความมั่นใจสูงไม่ข้าม Human Confirmation |

---

## 3. Steps Required to Complete Real TFLite Integration
1. เตรียม Dataset 12 คลาส (Open Dataset 70% + ภาพถ่ายในถุงพลาสติก/ตู้เย็นจริง 30%) บน Roboflow
2. รัน `ml_pipeline/notebooks/02_train_yolo11n_colab.ipynb` บน Google Colab (T4 GPU)
3. ตรวจสอบ Input/Output Tensor Shape & Type จริงของไฟล์ `.tflite` ที่ได้ (ด้วย Python `tf.lite.Interpreter` หรือ Netron)
4. วางไฟล์ที่ `flutter_app/assets/ml/yolo11n_ingredients_fp16.tflite` และประกาศใน `pubspec.yaml`
5. สร้าง `TfliteSnapDetectService implements SnapDetectService` และสลับใน `snapDetectServiceProvider`

