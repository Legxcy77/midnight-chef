# MidnightChef — Full Technical & UX/UI Architecture Blueprint

เอกสารพิมพ์เขียวหลักของโปรเจค **MidnightChef** ครอบคลุมตั้งแต่ System Flow, Data Schema, Core Algorithms, ML Pipeline (0-Cost), จนถึง UX/UI Specification ครบทั้ง 8 หน้าจอ

---

## 1. ภาพรวมคอนเซปต์ & ขอบเขต (Core Concept & Constraints)
- **กลุ่มเป้าหมาย:** คนทำอาหารไม่เป็น, เด็กหอ, และสายหิวดึกที่มีวัตถุดิบเหลือในตู้เย็นแต่ไม่รู้จะทำเมนูอะไร
- **งบประมาณ:** 0 บาท (0-Cost Architecture — ใช้ Google Colab Free GPU, On-Device TFLite/CoreML, Local JSON/Hive และ Supabase Free Tier)
- **การแบ่งระยะสเกล (3-Stage Scaling Plan):**
  1. **ระยะที่ 1 (Local-First MVP):** โมเดล YOLO รันบนมือถือ 100% + สูตรอาหารเก็บใน Local JSON & Hive
  2. **ระยะที่ 2 (Cloud Sync & Active Learning):** ซิงค์สูตรอาหารและเก็บ Log การแก้ไขป้ายวัตถุดิบขึ้น Supabase PostgreSQL (พร้อม RLS)
  3. **ระยะที่ 3 (Hybrid AI Expansion):** เชื่อมต่อ FastAPI สำหรับฟีเจอร์คำนวณโภชนาการเชิงลึกและระบบแจ้งเตือนวันหมดอายุของสดในตู้เย็น

---

## 2. รายชื่อ 12 คลาสวัตถุดิบชุดแรก (Focus Classes)
เน้น **หมู + ไข่ + ผักยอดฮิต** เพื่อให้โมเดลมีความแม่นยำสูงสุดในสภาพแวดล้อมตู้เย็นไทย:
1. `0: minced_pork` (`ing_minced_pork`) — หมูสับ
2. `1: sliced_pork` (`ing_sliced_pork`) — หมูชิ้น
3. `2: pork_belly` (`ing_pork_belly`) — หมูสามชั้น
4. `3: egg` (`ing_egg`) — ไข่ไก่
5. `4: cabbage` (`ing_cabbage`) — กะหล่ำปลี
6. `5: chinese_kale` (`ing_chinese_kale`) — คะน้า
7. `6: morning_glory` (`ing_morning_glory`) — ผักบุ้ง
8. `7: onion` (`ing_onion`) — หอมหัวใหญ่
9. `8: tomato` (`ing_tomato`) — มะเขือเทศ
10. `9: garlic` (`ing_garlic`) — กระเทียม
11. `10: chili` (`ing_chili`) — พริกขี้หนู/พริกจินดา
12. `11: spring_onion` (`ing_spring_onion`) — ต้นหอม

---

## 3. Core Algorithms & Decision Rules

### 3.1 YOLO Confidence Gate & Top-2 Disambiguation
- **High Confidence (`>= 0.70`):** ยืนยันเข้า `confirmedIngredientIds` อัตโนมัติ (ป้ายสีเขียว)
- **Ambiguous Zone (`0.45 – 0.69`):** สร้างตัวเลือก **Top-2 Disambiguation Chip** (ป้ายสีเหลือง) เพื่อให้ผู้ใช้จิ้มยืนยันระหว่างคลาสอันดับ 1 กับคลาสคู่สับสน (`confusing_pairs_map`)
- **Noise Zone (`< 0.45`):** ตัดทิ้ง ไม่แสดงผลให้รกหน้าจอ

### 3.2 Recipe Matching Engine
- **Equipment Constraint:** กรองเมนูที่ใช้อุปกรณ์ที่ผู้ใช้ไม่มีใน `My Kitchen` ออกทันที
- **One-Pan Filter:** กรองเฉพาะเมนู `is_one_pan == true` เมื่อเปิดโหมดขี้เกียจล้างจาน
- **Tier Classification:**
  - `readyToCook (ครบ 100%)`: มีวัตถุดิบหลักครบทุกตัว (รวมกรณีใช้วัตถุดิบทดแทน `substitutes`)
  - `missingOne (ขาด 1 อย่าง)`: ขาดวัตถุดิบหลัก (`is_essential == true`) เพียง 1 รายการ
  - `notMatched`: ขาดวัตถุดิบหลักตั้งแต่ 2 รายการขึ้นไป

### 3.3 Kitchen Serving Scaler
- คำนวณปริมาณเครื่องปรุงตามจำนวนจาน (`1x`, `2x`, `3x`, `4x`) และปัดเศษให้ลงล็อก **`0.5` (ครึ่งช้อน)** เสมอ เพื่อแสดงผลเป็นภาษาครัวที่ตวงได้จริง เช่น `"ครึ่ง ช้อนชา"`, `"1 ช้อนกินข้าว"`, `"1 กับอีกครึ่ง ช้อนกินข้าว"`

---

## 4. UX/UI Screen Inventory (8 Screens)
1. **Screen 1 — My Kitchen Setup:** ติ๊กอุปกรณ์ทำครัว + เครื่องปรุงติดบ้านครั้งเดียวจบ
2. **Screen 2 — Midnight Kitchen Dashboard:** หน้าแรกเข้าถึงปุ่มส่องกล้องและปุ่มจิ้มเลือกเอง (Quick Tap) ในคลิกเดียว
3. **Screen 3 — Smart Camera Scanner (Snap & Detect):** กล้องพร้อม Frame Guide แนะนำการวางวัตถุดิบแยกชิ้น
4. **Screen 4 — Ingredient Confirm & Quick Tap:** ตรวจทาน Tag สีเขียว, จิ้มเลือก Top-2 สีเหลือง, หรือกดบวกเพิ่มจากหมวดหมู่
5. **Screen 5 — Menu Match & Filters:** แท็บแยกเมนู *พร้อมทำ 100%* vs *ขาด 1 อย่าง* พร้อมป้ายแคลอรีและตัวกรองกระทะเดียว
6. **Screen 6 — Recipe Detail & Serving Scaler:** ปรับจำนวนจาน ดูแคลอรีรวม และเช็กลิสต์เครื่องปรุงหน่วยช้อนกินข้าวพร้อมคำแนะนำวิธีตวง
7. **Screen 7 — Step-by-Step Cooking Mode:** การ์ดสอนทำทีละขั้น ฟอนต์ใหญ่ เปิด `Wakelock` กันจอดับ กล่องบอกจุดสังเกตความสุก (`Visual Cue`) และปุ่มจับเวลานับถอยหลังในตัว
8. **Modal 8 — Taste Fixer & Finish Summary:** แผ่นช่วยเหลือเมื่อปรุงรสพลาด (เค็มไป/จืดไป/แฉะไป) และสรุปแคลอรีพร้อมแนะนำเมนูถัดไปจากของที่เหลือ (`Leftover Chain`)

