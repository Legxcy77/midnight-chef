# 📊 MidnightChef — ML Experiment & Training Log

บันทึกผลการทดลองเทรนโมเดลตรวจจับวัตถุดิบอาหาร 12 คลาส (`YOLO11n` / `YOLOv8n`) สำหรับใช้ประกอบรายงานวิชา Machine Learning และ Portfolio

---

## 1. Dataset Version History

| Dataset Version | Total Images | Train / Val / Test | Open Dataset : Self-Captured | Notes |
| :--- | :---: | :---: | :---: | :--- |
| `v0.1-baseline` | TBD | 75% / 15% / 10% | 70% : 30% | 12 คลาสหลัก (หมู 3, ไข่ 1, ผัก 8) รวมภาพถ่ายในถุงพลาสติกและแสงไฟห้องตอนกลางคืน |

---

## 2. Model Training Runs (Google Colab T4 GPU)

| Run ID | Model | Image Size | Epochs | Batch | mAP@50 | mAP@50-95 | Precision | Recall | Exported TFLite Size |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `run-001` | `yolo11n.pt` | `640x640` | 80 | 16 | TBD | TBD | TBD | TBD | ~5.8 MB (FP16) |

---

## 3. Per-Class Confusion & Threshold Tuning Notes

- **High Confidence Threshold:** `0.70` (ยืนยันวัตถุดิบอัตโนมัติ)
- **Ambiguous / Top-2 Threshold:** `0.45 – 0.69` (ส่งให้ผู้ใช้จิ้มยืนยันบนหน้าจอ Confirm)
- **Discard Threshold:** `< 0.45`

