# MidnightChef v2.0 — Phase 2 Implementation Plan (Figma-to-Flutter)

> **Figma Source of Truth:** `https://www.figma.com/design/dKr5pE0LeSEuQMGMwegPHQ` (14 Screens: `00`–`09`)
> **Visual Identity:** Clean White (`#FFFFFF`), Deep Charcoal (`#1B1B1D`), Soft Zinc (`#F5F5F6`), Border (`#E3E3E8`), Monochrome Vector Icons (Zero Colorful Emojis), `Noto Sans Thai`, Buddy Chef Cat Mascot (`เชฟเพื่อนซี้`).

---

## Core System Flow (Verified)

1. **First Launch (`hasCompletedKitchenSetup == false`):**
   `00 Load Screen` → กด **`เริ่มต้นใช้งาน`** → **`02 My Kitchen` (Setup Mode)** → กด **`บันทึกและเข้าหน้าหลัก`** → **`01 Discovery`**
2. **Returning Launch (`hasCompletedKitchenSetup == true`):**
   `00 Load Screen` → เข้า **`01 Discovery`** โดยตรง
3. **Discovery & Inventory Loop:**
   `01 Discovery` ↔ `02 My Kitchen` / `03 Manual Input` / `04 Snap & Detect` → `05 Ingredient Confirm` → `01 Discovery`
4. **Cooking Loop:**
   `06 Recipe Detail` → `07 Prep Mode` → `08 Cooking in Pan (Steps 1..N + Taste Check + Quick Fix + Voice + Buddy Mascot)` → `09 Victory Summary`

---

## Phase-by-Phase Execution Plan

### Phase 2.1 — Design System, Domain Flags & Entry Flow (`00 Load` + `02 My Kitchen` Gate)
- **Scope:**
  1. สร้าง Design System กลางใน `flutter_app/lib/core/theme/`:
     - `app_colors.dart` (Clean White, Deep Charcoal `#1B1B1D`, Zinc surfaces, Coral/Amber safety tokens)
     - `app_typography.dart` (Thai-friendly hierarchy, tabular numbers for timers/scalers)
     - `app_theme.dart` (ThemeData กลางให้ทุกหน้าใช้ร่วมกัน — แทน Dark theme เดิม)
  2. อัปเดต `UserKitchenProfile` (`recipe_models.dart`):
     - เพิ่ม `bool hasCompletedKitchenSetup` (default `false`, serialize ลง Hive, backward-compatible กับข้อมูลเดิม)
  3. สร้าง/อัปเกรด **`00 Load Screen`** (`load_screen.dart`):
     - เปลี่ยนจากหน้า Aurora มืดเป็นหน้า Clean White Editorial ตาม Figma (`4:2`): ภาพชามข้าวไทยด้านบน + วงโคจรเส้นประ + 3 จุดวัตถุดิบ (`ไข่`, `ผัก`, `หมู`) + แคปซูลกระจกฝ้า `AI · 12 วัตถุดิบไทย ออฟไลน์ 100%` + พาดหัว 2 โทน (`ทำกินเอง` / `ง่ายเหมือนมีเชฟ`) + ปุ่ม `เริ่มต้นใช้งาน`
     - เช็ก `hasCompletedKitchenSetup`: ถ้า `false` พาไป `MyKitchenScreen(isInitialSetup: true)`, ถ้า `true` พาไป `RecipeDiscoveryScreen`
  4. อัปเกรด **`02 My Kitchen`** (`my_kitchen_screen.dart`):
     - ปรับ UI เป็น Clean White + Monochrome Chip Grids 3 โซน (อุปกรณ์, เครื่องปรุงติดบ้าน, ข้อจำกัด & แพ้อาหารสีเตือน Coral)
     - เมื่อบันทึกครั้งแรก ตั้ง `hasCompletedKitchenSetup = true` แล้วนำทางเข้า `RecipeDiscoveryScreen`
- **Verification Gate:** `flutter analyze` + `flutter test` (อัปเดต `load_screen_test.dart`, `my_kitchen_test.dart`) ผ่าน 100% ก่อนขึ้น Phase 2.2

---

### Phase 2.2 — Discovery & Manual Input (`01 Discovery` + `03 Manual Input`)
- **Scope:**
  1. อัปเกรด **`01 Discovery`** (`recipe_discovery_screen.dart`) ตาม Figma (`1:2`):
     - Top Bar: `MidnightChef` / `ดึกนี้ทำอะไรกินดี` + ปุ่มเมนูซ้าย / ปุ่มครัวฉันขวา (ไม่มี Location dropdown)
     - Dark Hero Card: `สแกนของในตู้เย็น` + `AI ออฟไลน์ · 12 วัตถุดิบไทย` + ปุ่มขาว `เปิดกล้องสแกน`
     - Search Bar + ปุ่มสลับ `เลือกวัตถุดิบเอง`
     - แถวตัวกรองวงกลม Monochrome 5 ปุ่ม (`ทำได้เลย`, `ขาด 1 อย่าง`, `กระทะเดียว`, `≤10 นาที`, `Solo`) — ไม่มีอีโมจิ
     - การ์ดเมนู 2 คอลัมน์เต็มใบ + Dark Scrim + ป้ายสถานะ (`ทำได้เลย` / `ขาด: ...`)
     - Bottom Navigation Bar 4 แท็บ (`หน้าแรก`, `เลือกเอง`, `สแกน`, `ครัวฉัน`)
  2. อัปเกรด **`03 Manual Input`** (`manual_ingredient_input_screen.dart`) ตาม Figma (`1:4`):
     - ช่องค้นหา + แท็บหมวดหมู่ (`ทั้งหมด (12)`, `เนื้อสัตว์`, `ผัก`, `เครื่องเทศ`)
     - ตาราง 3 คอลัมน์ครบ 12 วัตถุดิบไทยพร้อม Monochrome vector badge + เลือกปริมาณ (`น้อย / พอดี 1 จาน / เยอะ`)
     - ปุ่มล่าง `ดูเมนูที่ทำได้ (X เมนู)`
- **Verification Gate:** `flutter analyze` + `flutter test` + ตรวจบน Android Emulator

---

### Phase 2.3 — Scan, Confirmation & Recipe Detail (`04 Snap` + `05 Confirm` + `06 Detail`)
- **Scope:**
  1. สร้าง/ปรับปรุง **`04 Snap & Detect`** Viewfinder UI (`1:5`):
     - กรอบสแกนขอบมน + เส้นเลเซอร์สแกน + ปุ่ม `<` / เลือกรูป / ชัตเตอร์ (ทำงานร่วมกับ `image_picker` / `camera` ตามอุปกรณ์)
  2. อัปเกรด **`05 Ingredient Confirm`** (`ingredient_confirm_screen.dart`) ตาม Figma (`1:6`):
     - แถบสรุปภาพที่สแกน + การ์ดวัตถุดิบที่มั่นใจพร้อมตัวเลือกปริมาณ `น้อย / พอดี 1 จาน / เยอะ`
     - การ์ด Top-2 Disambiguation (`ไม่แน่ใจระหว่าง 2 อย่างนี้ กรุณาเลือก`)
  3. อัปเกรด **`06 Recipe Detail`** (`recipe_detail_screen.dart`) ตาม Figma (`1:7`):
     - Carousel ภาพอาหาร + ชื่อเมนู + `เวลา / อุปกรณ์ / พลังงาน` (ไร้สีอีโมจิ)
     - หัวข้อ `วัตถุดิบที่ต้องใช้` + ปุ่มปรับเสิร์ฟ `− 1 จาน +` (`KitchenScaler`) + หน่วยช้อนตวง
     - ปุ่มล่าง `เริ่มเตรียมของ (Prep Mode)`
- **Verification Gate:** `flutter analyze` + `flutter test` + ทดสอบ flow `01 → 04 → 05 → 01 → 06` บน Emulator

---

### Phase 2.4 — Stove-Side HUD, Buddy Mascot, Voice TTS & Victory (`07` + `08` + `09`)
- **Scope:**
  1. เพิ่ม Model & Service สำหรับเสียงพากย์:
     - เพิ่ม field `String? voiceScriptTh` ใน `RecipeStep` (fallback ไป `instructionTh` อัตโนมัติ)
     - เพิ่ม `flutter_tts` ใน `pubspec.yaml` + สร้าง `VoiceGuidanceService` (Offline 100%, เปิด/ปิดเสียง, พูดซ้ำ)
  2. สร้าง Widget **`BuddyChefBanner`**:
     - วาดมาสคอตน้องเชฟแมว Monochrome Line-Art (`CustomPaint` หรือ bundled SVG/asset เบาๆ) + ขยับเบาๆ เมื่อกำลังพูด + Speech Bubble คำพูดเชฟเพื่อนซี้
  3. อัปเกรด **`07 Prep Mode`**, **`08 Cooking HUD`** (รวมขั้นลงกระทะ + เทซอส + ขั้นชิมรสก่อนปิดเตา + `กู้ชีพ Quick Fix` + วงแหวน Timer ขนาดใหญ่ `01:00` + ปุ่ม `พูดซ้ำ` / `ขั้นต่อไป`), และ **`09 Victory Summary`** (`เวลาที่ใช้`, `ล้างจาน 1 ใบ`, `ความสำเร็จ 100%`)
- **Verification Gate:** `flutter analyze` + `flutter test` + ทดสอบครบทั้ง Cooking flow บน Emulator

---

### Phase 2.5 — Build-Time Local Ollama Content Pipeline & YOLO11n Readiness
- **Scope:**
  1. สร้างสคริปต์ `ml_pipeline/scripts/enrich_recipes_ollama.py`:
     - เรียก Local Ollama บน Mac เพื่อสร้าง/ขัดเกลา `voice_script_th` สไตล์ **"เชฟเพื่อนซี้"** และขยายคลังสูตรอาหาร
     - ผ่านตัวตรวจ `Schema + Canonical ID + Allergen Safety` และ `evaluate_recipe_engine.py` ก่อนเขียนลง `assets/data/recipes_seed.json`
  2. เตรียมและทดสอบโมเดล YOLO11n `.tflite` จริงใน `flutter_app/assets/ml/`
- **Verification Gate:** `evaluate_recipe_engine.py` + `flutter test` + End-to-End QA บนอุปกรณ์จริง
