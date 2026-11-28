# MidnightChef v2.0 — Full Technical & UX/UI Architecture Blueprint

เอกสารพิมพ์เขียวหลักของโปรเจค **MidnightChef (v2.0 Refactored Edition)** อัปเกรดเพื่อรองรับข้อจำกัดในห้องครัวจริงสำหรับคนทำอาหารไม่เป็น 100%

---

## 1. สิ่งที่เพิ่มและปรับปรุงในสถาปัตยกรรม v2.0 (Key Architectural Upgrades)

| หมวดหมู่ | แผนเดิม (v1.0) | แผนอัปเกรดใหม่ (v2.0 — ใช้งานในครัวจริงได้ดีกว่าเดิม) |
| :--- | :--- | :--- |
| **1. My Kitchen Setup** | เก็บเฉพาะเครื่องปรุงติดบ้าน + อุปกรณ์ครัว | เพิ่ม **Dietary Blacklist (Hard Filter)** เช่น *ไม่กินหมู, แพ้อาหารทะเล, แพ้ถั่ว, ไม่กินเผ็ด* เพื่อคัดเมนูต้องห้ามออกตั้งแต่ด่านแรก |
| **2. AI Camera & Portion** | สแกนวัตถุดิบ + เลือกจำนวนจาน (`1-4 จาน`) | ใช้ **Snap & Detect + Torch Toggle** (ถ่ายภาพนิ่ง $\rightarrow$ ย่อขนาด $\rightarrow$ รัน Inference ครั้งเดียว $\rightarrow$ ปิดกล้องทันทีกันเครื่องร้อน) และเพิ่ม **Rough Portion Selector (`Small น้อย`, `Normal ปกติ`, `Large เยอะ`)** สำหรับกะปริมาณของสดด้วยสายตาโดยไม่ต้องมีตาชั่ง |
| **3. 3-Tier Matching Engine** | แยกแค่ *ครบ 100%* กับ *ขาด 1 อย่าง* | **Tier 1 (Hard Filter):** ตัดเมนูที่ขัดกับ Dietary Blacklist หรือไม่มีอุปกรณ์ทิ้งทันที<br>**Tier 2 (100% Ready + Solo Survival):** เมนูที่ของครบ รวมถึงเมนู **"Solo Survival"** (มีของสดแค่ 1 อย่าง เช่น ไข่ไก่ ก็รอดตายได้)<br>**Tier 3 (Missing Only 1 Item):** บอกชัดเจนว่าต้องซื้ออะไรเพิ่มอีกแค่ชิ้นเดียว |
| **4. Prep vs. Cook Separation** | รวมขั้นตอนหั่นและผัดไว้ในการ์ดเดียวกัน | แยกเป็น **Phase 1: Prep Mode (ยังไม่เปิดเตา)** ให้ล้าง-หั่น-ผสมซอสรอไว้ให้เสร็จก่อน เพื่อไม่ให้มือใหม่ลนตอนน้ำมันร้อน แล้วค่อยเข้า **Phase 2: Cooking Mode (เปิดเตา)** |
| **5. Dual-Unit Heating** | บอกแค่ "ไฟกลาง/ไฟแรง" ในข้อความ | แยกโครงสร้าง `heat_control` ชัดเจน:<br>• **เตาแก๊ส/กระทะ (ไม่มีตัวเลของศา):** ระบุระดับไฟ (`Low`, `Medium-Low`, `Medium`, `High`) พร้อมคำอธิบายวิธีดูเปลวไฟ/ลูกบิด<br>• **หม้อทอดฯ / ไมโครเวฟ:** ระบุตัวเลข `°C` หรือ `Watt` ชัดเจน |
| **6. Check-in Timer & Panic Drawer** | ตัวจับเวลาถอยหลังธรรมดา + แก้รสพลาด | เพิ่มปุ่ม **`+1 นาที (ยังไม่สุก)`** คู่กับปุ่ม **`สุกตามจุดสังเกตแล้ว ➔`** เมื่อหมดเวลา พร้อมเพิ่ม **Visual + Audio Cues** (ทั้งสีและเสียงฉ่าในกระทะ) และวิธีแก้ปัญหากระทะไหม้/ติดกระทะใน **Panic / Quick-Fix Drawer** |

---

## 2. Scalable Feature-First Folder Structure (Flutter)

```text
flutter_app/lib/
├── main.dart
├── core/
│   ├── theme/                        # Warm Dark Kitchen Theme
│   └── utils/
│       └── kitchen_scaler.dart       # Dynamic Seasoning Scaler (Portion x Servings -> 0.5 Spoon Rounding)
├── domain/
│   ├── models/
│   │   └── recipe_models.dart        # Recipe, PrepStep, CookingStep, HeatControl, DietaryBlacklist
│   └── services/
│       ├── yolo_evaluation_service.dart   # Snap & Detect Confidence Gate (<0.55 Fallback / Top-2)
│       └── recipe_matching_service.dart   # 3-Tier Rule-Based Recipe Matcher + Solo Survival
├── data/
│   └── datasources/
│       └── local_json_datasource.dart     # Phase 1 Offline JSON Loader (ready for Phase 2 Supabase Repo)
└── presentation/
    └── screens/
        ├── my_kitchen_screen.dart         # Pantry + Equipment + Dietary Blacklist
        ├── ingredient_confirm_screen.dart # Torch + Snap & Detect + Rough Portion (Small/Normal/Large)
        ├── recipe_detail_screen.dart      # Prep Checklist Preview + Portion/Serving Scaler
        └── cooking_mode_screen.dart       # Phase 1 Prep Mode -> Phase 2 Dual-Unit Heat + (+1 min) Timer + Panic Drawer
```
