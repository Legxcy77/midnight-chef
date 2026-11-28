# 🍳 MidnightChef (เชฟยามดึก)

> **AI Kitchen Assistant for Beginners & Late-Night Cravings**  
> เปลี่ยนของเหลือในตู้เย็นให้กลายเป็นเมนูที่ทำได้จริง พร้อมโหมดจับมือทำทีละขั้นตอน (Flutter + On-Device YOLO11n · 0-Cost Architecture)

---

## ✨ จุดเด่นของระบบ (Key Features)

1. **📷 On-Device AI Ingredient Scanner + Human-in-the-Loop**
   - สแกนวัตถุดิบสดในตู้เย็นด้วยโมเดล **YOLO11n (TFLite / CoreML)** แบบ Offline 100% ไม่เสียค่า API
   - โฟกัส 12 วัตถุดิบหลักประจำตู้เย็นไทย (*หมูสับ, หมูชิ้น, หมูสามชั้น, ไข่ไก่, กะหล่ำปลี, คะน้า, ผักบุ้ง, หอมหัวใหญ่, มะเขือเทศ, กระเทียม, พริก, ต้นหอม*)
   - ระบบ **Confidence Gate & Top-2 Disambiguation**: หากวัตถุดิบอยู่ในถุงพลาสติกหรือความมั่นใจก้ำกึ่ง (45%–69%) ระบบจะขึ้นตัวเลือก Top-2 ให้จิ้มยืนยันทันที พร้อมโหมด **Quick Tap** สำหรับวันขี้เกียจเปิดกล้อง
2. **🧂 My Kitchen Setup (ตั้งค่าครัวครั้งเดียวจบ)**
   - บันทึกเครื่องปรุงติดบ้าน (*น้ำมัน, น้ำปลา, ซีอิ๊วขาว, ซอสหอยนางรม, น้ำตาล, ข้าวสวย*) และอุปกรณ์ที่มี (*เตาแก๊ส, ไมโครเวฟ, หม้อทอดไร้น้ำมัน, หม้อหุงข้าว*) ลง Local Storage ไม่ต้องสแกนซ้ำทุกรอบ
3. **🎯 Smart Recipe Matching & Calorie Estimator**
   - แยกเมนูชัดเจนระหว่าง **"พร้อมทำทันที (ครบ 100%)"** กับ **"ขาดอีกแค่ 1 อย่าง (Missing 1)"**
   - รองรับการใช้วัตถุดิบทดแทนอัตโนมัติ (เช่น ใช้ *หมูชิ้น* แทน *หมูสับ*)
   - ตัวกรอง **กระทะเดียว/ล้างน้อย (One-Pan)** และแสดง **แคลอรี & โปรตีนต่อจาน** ตั้งแต่วันแรก
4. **👨‍🍳 Step-by-Step Cooking Mode (ออกแบบเพื่อคนทำอาหารไม่เป็น)**
   - **Real Kitchen Units & Serving Scaler:** ตวงเครื่องปรุงด้วยหน่วย **"ช้อนกินข้าว / ช้อนชา"** พร้อมปรับจำนวนจาน (`1x`, `2x`, `3x`) ที่ปัดเศษหน่วยช้อนและคำนวณแคลอรีใหม่อัตโนมัติ
   - **Visual Cue:** บอกจุดสังเกตความสุกชัดเจนในทุกขั้นตอน
   - **Built-in Countdown Timer & Wakelock:** จับเวลาในหน้าการ์ดพร้อมสั่นเตือน และล็อกหน้าจอไม่ให้ดับระหว่างมือเปื้อน
   - **Taste Fixer (🆘 แก้รสพลาด):** ทริคกู้ชีพทันทีเมื่อเผลอทำเค็มไป จืดไป หรือแฉะไป

---

## 🏗️ สถาปัตยกรรมระบบ (System Architecture)

```text
midnight-chef/
├── docs/                              # พิมพ์เขียวสถาปัตยกรรม & บันทึกผลการทดลอง ML
│   ├── ARCHITECTURE_BLUEPRINT.md
│   └── ML_EXPERIMENT_LOG.md
├── supabase/                          # PostgreSQL Schema & Row Level Security (Phase 2)
│   └── schema_and_rls.sql
├── ml_pipeline/                       # Python + YOLO11n Training & Evaluation Pipeline
│   ├── requirements.txt
│   ├── dataset_config/
│   │   └── thai_ingredients_12.yaml
│   ├── scripts/
│   │   └── train_and_export_yolo.py
│   └── exported_models/
│       └── labels.txt
└── flutter_app/                       # Flutter Mobile Application (Offline-First Clean Architecture)
    ├── pubspec.yaml
    ├── .env.example.json
    ├── assets/
    │   ├── data/
    │   │   ├── ingredients_catalog.json
    │   │   └── recipes_seed.json
    │   └── ml/
    │       └── labels.txt
    └── lib/
        ├── main.dart
        ├── core/utils/kitchen_scaler.dart
        └── domain/
            ├── models/
            └── services/
                ├── yolo_evaluation_service.dart
                └── recipe_matching_service.dart
```

---

## 🚀 Roadmap การพัฒนา (4 Milestones)

- [x] **Milestone 1: Foundation & Data Contract** — วางโครงสร้าง Monorepo, JSON Schema, และ Core Domain Services (`KitchenScaler`, `RecipeMatchingService`, `YoloEvaluationService`)
- [ ] **Milestone 2: Python ML Pipeline & On-Device YOLO** — เก็บ Dataset 12 คลาส (Open Dataset 70% + ภาพถ่ายของจริงในถุงพลาสติก 30%), เทรน YOLO11n บน Google Colab, และ Export เป็น FP16 TFLite
- [ ] **Milestone 3: Core Flutter MVP App** — พัฒนา UI ครบ 8 หน้าจอ (My Kitchen, Scanner, Confirm/Quick Tap, Menu Match, Recipe Detail, Cooking Mode, Taste Fixer)
- [ ] **Milestone 4: Cloud Sync & Active Learning** — เชื่อมต่อ Supabase PostgreSQL (RLS) และระบบเก็บ Feedback Log เพื่อนำกลับมา Retrain โมเดล

---

## 🛠️ การเริ่มต้นใช้งาน (Getting Started)

### 1. ฝั่ง Machine Learning (`ml_pipeline/`)
```bash
cd ml_pipeline
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

### 2. ฝั่ง Mobile App (`flutter_app/`)
```bash
cd flutter_app
flutter pub get
flutter test
flutter run --dart-define-from-file=.env.example.json
```
