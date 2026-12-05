# Google AI Studio Setup (Build-Time Content & Voice Scripts)

> ใช้ **Google AI Studio** เฉพาะตอนพัฒนาบนเครื่อง Mac เพื่อสร้างและขัดเกลาบทพูด **"เชฟเพื่อนซี้"** (`voice_script_th`) ลงใน `recipes_seed.json` เท่านั้น — **ห้ามนำ API Key ไปใส่ในโค้ด Flutter** เพื่อให้แอปบนมือถือทำงานแบบ **Offline 100% และไม่มีค่าใช้จ่าย API**

---

## 1. ขอ API Key ฟรีจาก Google AI Studio
1. เข้าเว็บ `https://aistudio.google.com/` แล้วล็อกอินด้วยบัญชี Google
2. กดปุ่ม **Get API key** → **Create API key**
3. คัดลอก Key เก็บไว้

---

## 2. ตั้งค่า `.env` ในเครื่อง (ปลอดภัย ไม่ถูก Push ขึ้น Git)
สร้างไฟล์ `.env` ที่โฟลเดอร์หลักของโปรเจกต์ (`/Users/pawalit/.gemini/antigravity/scratch/midnight-chef/.env`) โดยก๊อปจาก [`.env.example`](file:///Users/pawalit/.gemini/antigravity/scratch/midnight-chef/.env.example):

```bash
cd /Users/pawalit/.gemini/antigravity/scratch/midnight-chef
cp .env.example .env
```

แล้วเปิด `.env` ใส่ Key ของคุณลงไปแทน `your_google_ai_studio_api_key_here` (ไฟล์ `.env` อยู่ใน `.gitignore` แล้ว ไม่หลุดขึ้น GitHub แน่นอน)

---

## 3. ทดสอบสร้างบทพูด "เชฟเพื่อนซี้" (Dry Run 1 เมนู)
รันสคริปต์ [enrich_voice_scripts_gemini.py](file:///Users/pawalit/.gemini/antigravity/scratch/midnight-chef/ml_pipeline/scripts/enrich_voice_scripts_gemini.py) เพื่อดูตัวอย่างบทพูดก่อนเขียนลงไฟล์จริง:

```bash
python3 ml_pipeline/scripts/enrich_voice_scripts_gemini.py --recipe-id rec_001_pork_egg_fried_rice --dry-run
```

---

## 4. อัปเดตบทพูดเข้า `recipes_seed.json` ทั้งหมด + ตรวจความปลอดภัย
เมื่อเช็กภาษาพูดแล้วถูกใจ ให้รันคำสั่งนี้เพื่อบันทึกลง `flutter_app/assets/data/recipes_seed.json` และตรวจ Data Integrity ทันที:

```bash
python3 ml_pipeline/scripts/enrich_voice_scripts_gemini.py
python3 ml_pipeline/scripts/evaluate_recipe_engine.py
```
