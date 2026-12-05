# MidnightChef v2.0 — Phase 2 Roadmap, UX/UI Overhaul & Offline Content Pipeline Spec

> **สถานะเอกสาร:** Draft Baseline (จัดทำหลังรัน Android Emulator สำเร็จ และกำลังรอ UI Reference จากผู้ใช้)
> **เป้าหมายหลัก:** ยกระดับ MidnightChef จาก "Prototype ที่ระบบหลังบ้านทำงานครบ" ให้เป็น **"แอปทำอาหารยามดึกที่สวย สบายตา ใช้งานมือเดียวได้จริง และมีเสียงเชฟเพื่อนซี้คอยบอกแบบ Offline 100%"**

---

## 1. สถานะปัจจุบัน (Verified Baseline)

- **Flutter & Dart:** `3.50.1` / `3.14.0`, รัน `flutter test` ผ่าน `37/37` tests
- **Python Engine Evaluation:** `ml_pipeline/scripts/evaluate_recipe_engine.py` ผ่าน `3/3` tests
- **Android Build & Emulator:** Build `app-debug.apk` สำเร็จ (แก้ปัญหา Thai `BuddhistCalendar` ใน [gradle.properties](file:///Users/pawalit/.gemini/antigravity/scratch/midnight-chef/flutter_app/android/gradle.properties) ด้วย `-Duser.language=en -Duser.country=US`) และเปิดทดสอบบน Android Emulator (API 37) ได้แล้ว
- **หน้าจอที่มีอยู่ในปัจจุบัน** (`flutter_app/lib/presentation/screens/`):
  1. `recipe_discovery_screen.dart` — หน้าแรก / ค้นหาเมนู
  2. `my_kitchen_screen.dart` — ตั้งค่าเครื่องปรุงติดบ้าน อุปกรณ์ และข้อจำกัดอาหาร
  3. `manual_ingredient_input_screen.dart` — เลือกวัตถุดิบเอง (Quick Tap)
  4. `ingredient_confirm_screen.dart` — ยืนยันวัตถุดิบหลัง Snap & Detect
  5. `recipe_detail_screen.dart` — รายละเอียดเมนู + ปรับจำนวนเสิร์ฟ (Kitchen Scaler)
  6. `cooking_mode_screen.dart` — Prep Mode + Cooking Mode + Timer + Quick Fix

---

## 2. สิ่งที่ยังค้างอยู่และ "ต้องทำ" จาก Phase 1 (Technical & Release Gaps)

| ลำดับ | รายการ | สถานะปัจจุบัน | สิ่งที่ต้องทำต่อ |
| :--- | :--- | :--- | :--- |
| **G1** | **โมเดล YOLO11n `.tflite` จริง** | ใน `flutter_app/assets/ml/` มีเฉพาะ `labels.txt` ยังไม่มีไฟล์ `.tflite` | เทรน/export โมเดลจาก `ml_pipeline/scripts/train_and_export_yolo.py` (12 วัตถุดิบหลัก) และทดสอบ inference จริงกับ `SnapDetectService` |
| **G2** | **ทดสอบกล้องจริงบนมือถือ (Physical Device QA)** | เทสบน Emulator เท่านั้น (ยังไม่มีกล้องจริงส่องตู้เย็น) | ทดสอบ Snap & Detect, การโฟกัส, แสงน้อย, และ `wakelock_plus` บนมือถือ Android จริง |
| **G3** | **Android Release Build Check** | ผ่านเฉพาะ `flutter build apk --debug` | ทดสอบ `flutter build apk --release` และตรวจขนาดไฟล์ APK หลังเพิ่มโมเดล + TTS |
| **G4** | **Git Hygiene** | มีการแก้ไข `gradle.properties` ในเครื่อง | Commit & push `flutter_app/android/gradle.properties` และเอกสารชุดนี้ขึ้น `origin/main` |
| **G5** | **iOS Toolchain (ทางเลือก)** | `CocoaPods` และ iOS Simulator runtime ยังไม่ได้ติดตั้ง | ติดตั้งเมื่อต้องการทดสอบ/ออก build ฝั่ง iOS (`brew install cocoapods` + โหลด iOS Simulator ใน Xcode) |

---

## 3. แผนยกเครื่อง UI/UX ใหม่ (Phase 2 Design Overhaul)

### ปัญหาที่พบใน UI ปัจจุบัน
1. **อึมคลึม (Low Visual Appetite):** พื้นหลังมืดทึบ + การ์ดเทาขอบหลายสี ทำให้ดูเหมือนหน้าปัดระบบมากกว่าแอปอาหาร
2. **รกและแออัด (Information Overload):** หน้า Discovery วางแท็บ + ชิปวัตถุดิบ + ปุ่มสแกน/เพิ่มของ + ฟิลเตอร์ + การ์ดข้อความยาว ไว้ในหน้าเดียวพร้อมกัน
3. **ขาดเอกลักษณ์ (Generic Material Defaults):** ยังใช้ Card/Chip พื้นฐานของ Material โดยไม่มี Design System กลาง

### แนวทางแก้ไข (รอเทียบกับ UI Reference ที่ผู้ใช้กำลังหามา)
1. **สร้าง Design System กลาง (`lib/core/theme/`):**
   - แยก `app_colors.dart`, `app_typography.dart`, `app_spacing.dart`, `app_decorations.dart`
   - กำหนด Palette ใหม่ที่ **สบายตา อบอุ่น น่ากิน** (เช่น Warm Cream Light เป็นหลัก หรือ Warm Charcoal + Saffron Amber + Herb Green — ตัดสินใจจาก Ref)
   - ใช้กติกา **Whitespace & Restraint:** 1 หน้าไม่เกิน 2–3 สีหลัก, ลดกรอบซ้อนกรอบ, เพิ่ม padding ระดับ `16–24px`
2. **จัดระเบียบโครงสร้างหน้าจอใหม่ (1 หน้า = 1 โฟกัส):**
   - **Discovery:** สรุปของในตู้เย็นเป็นแถบกะทัดรัด 1 แถว + การ์ดเมนูที่เน้นภาพ/ไอคอนอาหาร ชื่อเมนู เวลา และ badge สำคัญ 1–2 จุด (ย้ายรายละเอียดเยอะๆ ไปอยู่หน้า Detail)
   - **Midnight Mood Picker:** ปุ่มลัดอารมณ์ก่อนเลือกเมนู เช่น *ขี้เกียจสุดๆ (≤10 นาที กระทะเดียว)* / *หิวจัด* / *เบาๆ ก่อนนอน*
3. **Micro-Interactions & Cozy Gamification (ใส่เท่าที่ช่วยใช้งานจริง):**
   - **Snap & Detect:** กรอบสแกน + ติ๊กถูกเด้งนุ่มๆ (Spring animation) เวลายืนยันวัตถุดิบ
   - **Prep Mode:** Tactile checklist (กดติ๊กแล้วขีดฆ่า + พับเก็บเบาๆ)
   - **Cooking Mode:** แถบ Quest Progress (*เตรียมของ → ลงกระทะ → ปรุง → เสร็จ!*) + แถบสีเปลี่ยนตามระดับไฟ (อ่อน/กลาง/แรง) + วงแหวนจับเวลาขนาดใหญ่
   - **Victory Summary Card:** สรุปหลังทำเสร็จ (*"สำเร็จใน X นาที · ล้างแค่ 1 ใบ · ประหยัดกว่าสั่งเดลิเวอรี"*)

---

## 4. โหมดทำอาหารแบบไม่ต้องมองจอ (Offline Hands-Free Voice Mode)

> **หลักการ:** ไม่รัน LLM/Ollama บนมือถือผู้ใช้ เพื่อให้เบา เร็ว ประหยัดแบต และทำงาน **Offline 100%**

- **เทคโนโลยี:** ใช้ On-Device Text-to-Speech (`flutter_tts`)
- **ฟีเจอร์ในหน้า Cooking Mode:**
  1. **Auto-Read Step:** พอเข้าขั้นใหม่ แอปอ่านบทพูดเชฟเพื่อนซี้ให้อัตโนมัติทันที
  2. **Hands-Free / No-Look Layout:** ตัวอักษรยักษ์อ่านง่ายจากระยะไกล + ปุ่มกดขนาดใหญ่พิเศษ 2 ปุ่ม (**"พูดซ้ำ"** / **"ขั้นต่อไป"**) เพื่อแตะได้แม้ถือตะหลิวหรือมือเปื้อน
  3. **Timer Voice Alert:** เมื่อจับเวลาครบ นอกจากเสียงเตือน ให้พูดบอกต่อทันทีว่าหมดเวลาแล้วและต้องทำอะไรต่อ
  4. **Quick Fix (ปุ่มกู้ชีพ):** กดแล้วอ่านวิธีแก้ปัญหาเฉพาะหน้าให้ฟังทันที (เช่น เค็มไป / กระทะไหม้ / น้ำแห้ง)

---

## 5. Build-Time Local Ollama Content Pipeline (ใช้ AI ตอนพัฒนา ไม่ใช่ตอนรันแอป)

> **แนวคิด:** ใช้ **Ollama บนเครื่องคอมพิวเตอร์นักพัฒนา (macOS)** ช่วยสร้างและขัดเกลาสูตรอาหาร + บทพูด **"เชฟเพื่อนซี้"** แล้วผ่านตัวตรวจความถูกต้อง (Deterministic Validator) ก่อนฝังลงใน `flutter_app/assets/data/recipes_seed.json`

### ทำไมต้องทำแบบ Build-Time?
- **ความเร็วในแอป = 0ms** (อ่านจาก JSON ตรงๆ ไม่ต้องรอโมเดลคิด)
- **Offline 100% บนมือถือ** ไม่กิน RAM เครื่องผู้ใช้ ไม่ต้องเสียค่า API และไม่มีความเสี่ยง AI หลอนเรื่องสารก่อภูมิแพ้ต่อหน้าผู้ใช้

### สถาปัตยกรรม Pipeline (แผนสร้างใน `ml_pipeline/scripts/`)
```text
[1. Prompt + Canonical Catalog]
   (12 วัตถุดิบหลัก + เครื่องปรุง + อุปกรณ์ + กฎมือใหม่)
          │
          ▼
[2. Local Ollama Generator / Rewriter]
   - สร้างสูตรใหม่ หรือขัดเกลาสูตรเดิมใน recipes_seed.json
   - เขียนฟิลด์ใหม่: `voice_script_th` (บทพูดเชฟเพื่อนซี้สั้นๆ ฟังเข้าใจใน 1 รอบ)
   - เพิ่มคำแนะนำแก้ปัญหา: `quick_fixes` ที่ตรงบริบทแต่ละเมนู
          │
          ▼
[3. Deterministic Safety & Schema Validator (Python)]
   - ตรวจ JSON schema ตรงกับ RecipeModels (schema_version 2.0.0+)
   - ตรวจ canonical `ingredient_id` / `required_equipment` ว่ามีอยู่จริงใน catalog
   - ตรวจ `allergens` ตามวัตถุดิบที่ใช้ (ห้ามปล่อย `allergen_verified: true` โดยไม่ผ่าน rule check)
   - รัน `evaluate_recipe_engine.py` ซ้ำเพื่อให้แน่ใจว่าสูตรใหม่ match กับเครื่องยนต์ในแอปได้ 100%
          │
          ▼
[4. Human Review -> Merge ลง recipes_seed.json -> Bundle ใน Flutter App]
```

### มาตรฐานบทพูด "เชฟเพื่อนซี้" (`voice_script_th`)
- **ความยาว:** ไม่เกิน 1–2 ประโยคสั้นๆ ต่อ 1 ขั้น (~5–8 วินาทีเมื่อ TTS อ่าน)
- **น้ำเสียง:** เป็นกันเอง ชัดเจน ไม่ใช้ศัพท์ยาก (เช่น แทน *"ผัดให้พอสุก"* ด้วย *"ผัดหมูสับให้เปลี่ยนเป็นสีขาวทั้งหมด ประมาณ 1 นาที อย่าให้ติดกระทะนะ"*)
- **โครงสร้างต่อขั้น:** `[การกระทำ] + [ปริมาณ/ระดับไฟ] + [จุดสังเกตด้วยตาหรือเวลา]`

---

## 6. ลำดับการลงมือทำต่อ (Execution Order)

1. **Step 1 — Design Alignment (รอ Ref จากผู้ใช้):**
   - รับ UI Reference 2–3 รูป + เลือก Mood (Light อุ่น / Dark อุ่น)
   - สร้าง Design System กลาง (`AppTheme`) และ Mockup หน้าหลักให้เห็นตรงกันก่อนรื้อโค้ด
2. **Step 2 — UI/UX Overhaul (หน้าจอหลัก 6 หน้า):**
   - ปรับโฉม `Discovery` → `My Kitchen` / `Manual Input` / `Confirm` → `Detail` → `Prep & Cooking Mode` + `Victory Card`
   - ทดสอบบน Android Emulator + `flutter test` ทุกครั้งหลังแก้แต่ละหน้า
3. **Step 3 — Offline Voice Cooking Mode (`flutter_tts`):**
   - เพิ่ม field `voice_script_th` ในโมเดลสูตรอาหาร (fallback ไปใช้ `instruction_th` ถ้ายังไม่มี)
   - สร้างบริการ `VoiceGuidanceService` และหน้า Hands-Free View
4. **Step 4 — Local Ollama Recipe & Voice Script Generator:**
   - เขียนสคริปต์ Python เชื่อม Ollama Local API (`http://localhost:11434`) + Schema/Allergen Validator
   - ขยายคลังสูตรอาหารและขัดเกลาบทพูดเชฟเพื่อนซี้ใน `recipes_seed.json`
5. **Step 5 — Real YOLO11n Model & Physical Device QA:**
   - เทรนและ export `.tflite` ลง `flutter_app/assets/ml/`
   - ทดสอบครบวงจรบนมือถือ Android จริง
