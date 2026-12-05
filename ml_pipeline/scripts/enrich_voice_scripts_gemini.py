"""
MidnightChef v2.0 — Build-Time Google AI Studio Voice Script Enricher
Generates natural spoken Thai "เชฟเพื่อนซี้" (`voice_script_th`) lines for each step
in `flutter_app/assets/data/recipes_seed.json` using the Gemini REST API.

Zero third-party dependencies (stdlib only). NEVER ships API keys into Flutter.
"""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import sys
import time
import urllib.error
import urllib.request

ROOT_DIR = Path(__file__).resolve().parents[2]
RECIPES_PATH = ROOT_DIR / "flutter_app" / "assets" / "data" / "recipes_seed.json"
ENV_PATH = ROOT_DIR / ".env"

BUDDY_SYSTEM_PROMPT = """คุณคือ "เชฟเพื่อนซี้ใจดี" ในแอป MidnightChef ที่ยืนอยู่ข้างเตาช่วยมือใหม่ทำอาหารตอนดึก
หน้าที่ของคุณคือแปลงขั้นตอนการทำอาหารให้เป็น "บทพูดภาษาไทยที่เป็นธรรมชาติ อบอุ่น ใจเย็น เป็นกันเอง เหมือนเพื่อนสนิทคอยบอกข้างๆ"
กติกา:
1. ความยาว 1-2 ประโยคสั้นๆ พูดจบใน 5-8 วินาที เหมาะสำหรับให้ระบบ Text-to-Speech อ่านออกเสียง
2. ใช้คำพูดเป็นกันเอง เช่น "อ่ะ...", "ฮึ่ย อย่าลืม...", "เบาไฟลงนิดนึงนะ...", "ไม่ต้องรีบนะ..."
3. คงปริมาณ ระดับไฟ และจุดสังเกตสำคัญจากต้นฉบับไว้ให้ครบ ห้ามแต่งข้อมูลหรือเปลี่ยนวัตถุดิบเอง
4. ห้ามใส่อีโมจิ หรือสัญลักษณ์แปลกๆ ที่ TTS อ่านแล้วสะดุด"""

PRO_SYSTEM_PROMPT = """คุณคือ "เชฟสายเป๊ะ" ในแอป MidnightChef ที่ยืนสอนมือใหม่อย่างใจเย็น ชัดเจน และมีหลักการทำอาหาร
หน้าที่ของคุณคือแปลงขั้นตอนการทำอาหารให้เป็น "บทพูดภาษาไทยที่สุภาพ นุ่มนวล น่าเชื่อถือ พร้อมบอกเหตุผลทางเทคนิคสั้นๆ ว่าทำไมต้องทำแบบนี้"
กติกา:
1. ความยาว 1-2 ประโยคกระชับ พูดจบใน 5-8 วินาที เหมาะสำหรับ Text-to-Speech
2. อธิบายเหตุผลสั้นๆ ให้คนทำเข้าใจหลักการ เช่น "...เพื่อให้กระเทียมหอมและไม่ขม", "...เพื่อให้ไข่เซตตัวนุ่มไม่แห้ง"
3. คงปริมาณ ระดับไฟ และจุดสังเกตสำคัญจากต้นฉบับไว้ให้ครบ ห้ามแต่งข้อมูลหรือเปลี่ยนวัตถุดิบเอง
4. ห้ามใส่อีโมจิ หรือสัญลักษณ์แปลกๆ ที่ TTS อ่านแล้วสะดุด"""


def load_env_file(path: Path) -> None:
    if not path.exists():
        return
    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        value = value.strip().strip('"').strip("'")
        if key and key not in os.environ:
            os.environ[key] = value


def call_gemini_voice_scripts(
    recipe: dict,
    api_key: str,
    model: str,
    system_prompt: str,
) -> dict[int, str]:
    steps_payload = [
        {
            "step_number": s["step_number"],
            "phase": s["phase"],
            "title_th": s["title_th"],
            "instruction_th": s["instruction_th"],
            "visual_cue_th": s.get("visual_cue_th"),
            "warning_tip_th": s.get("warning_tip_th"),
            "timer_seconds": s.get("timer_seconds"),
        }
        for s in recipe.get("steps", [])
    ]

    user_prompt = (
        f"เมนู: {recipe['name_th']}\n"
        f"คำอธิบาย: {recipe.get('subtitle_th', '')}\n\n"
        "สร้าง `voice_script_th` ให้ครบทุก `step_number` จากรายการขั้นตอนต่อไปนี้:\n"
        f"{json.dumps(steps_payload, ensure_ascii=False, indent=2)}"
    )

    body = {
        "systemInstruction": {"parts": [{"text": system_prompt}]},
        "contents": [{"role": "user", "parts": [{"text": user_prompt}]}],
        "generationConfig": {
            "temperature": 0.6,
            "responseMimeType": "application/json",
            "responseSchema": {
                "type": "ARRAY",
                "items": {
                    "type": "OBJECT",
                    "properties": {
                        "step_number": {"type": "INTEGER"},
                        "voice_script_th": {"type": "STRING"},
                    },
                    "required": ["step_number", "voice_script_th"],
                },
            },
        },
    }

    url = (
        f"https://generativelanguage.googleapis.com/v1beta/models/"
        f"{model}:generateContent?key={api_key}"
    )
    req = urllib.request.Request(
        url,
        data=json.dumps(body).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    last_error: Exception | None = None
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            text = data["candidates"][0]["content"]["parts"][0]["text"]
            items = json.loads(text)
            return {
                int(item["step_number"]): item["voice_script_th"].strip()
                for item in items
                if item.get("voice_script_th", "").strip()
            }
        except urllib.error.HTTPError as exc:
            last_error = exc
            if exc.code in (429, 500, 503) and attempt < 3:
                wait_s = 2 ** (attempt + 1)
                print(f"  [RETRY] HTTP {exc.code}, waiting {wait_s}s...", file=sys.stderr)
                time.sleep(wait_s)
                continue
            raise
    raise last_error or RuntimeError("Gemini request failed")


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Enrich recipes_seed.json with friendly Thai voice_script_th via Google AI Studio."
    )
    parser.add_argument(
        "--recipe-id",
        help="Process only a specific recipe ID (e.g. rec_001_pork_egg_fried_rice).",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Print generated scripts without modifying recipes_seed.json.",
    )
    parser.add_argument(
        "--persona",
        choices=["buddy", "pro"],
        default="buddy",
        help="Target persona script field: buddy (voice_script_th) or pro (voice_script_pro_th).",
    )
    parser.add_argument(
        "--overwrite",
        action="store_true",
        help="Regenerate voice_script_th even if a step already has one.",
    )
    args = parser.parse_args()

    load_env_file(ENV_PATH)
    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    model = os.environ.get("GEMINI_MODEL", "gemini-3.5-flash-lite").strip()

    if not api_key or api_key == "your_google_ai_studio_api_key_here":
        print(
            "ERROR: GEMINI_API_KEY is not set. Copy .env.example to .env and paste your Google AI Studio key.",
            file=sys.stderr,
        )
        return 1

    seed_data = json.loads(RECIPES_PATH.read_text(encoding="utf-8"))
    recipes = seed_data.get("recipes", [])
    targets = (
        [r for r in recipes if r.get("id") == args.recipe_id]
        if args.recipe_id
        else recipes
    )
    if not targets:
        print(f"ERROR: No matching recipe found for id={args.recipe_id!r}", file=sys.stderr)
        return 1

    target_field = "voice_script_pro_th" if args.persona == "pro" else "voice_script_th"
    system_prompt = PRO_SYSTEM_PROMPT if args.persona == "pro" else BUDDY_SYSTEM_PROMPT

    updated_steps = 0
    for recipe in targets:
        steps = recipe.get("steps", [])
        needs_update = args.overwrite or any(
            not s.get(target_field) for s in steps
        )
        if not needs_update:
            print(f"[SKIP] {recipe['id']} already has {target_field} for all steps.")
            continue

        print(f"[GEN:{args.persona}] {recipe['id']} ({recipe['name_th']}) via {model}...")
        try:
            generated = call_gemini_voice_scripts(
                recipe,
                api_key=api_key,
                model=model,
                system_prompt=system_prompt,
            )
        except urllib.error.HTTPError as exc:
            detail = exc.read().decode("utf-8", errors="replace")
            print(f"HTTP {exc.code} for {recipe['id']}: {detail}", file=sys.stderr)
            return 1

        for step in steps:
            num = int(step["step_number"])
            if num not in generated:
                print(
                    f"WARNING: Missing step {num} in Gemini output for {recipe['id']}",
                    file=sys.stderr,
                )
                continue
            if args.overwrite or not step.get(target_field):
                if args.dry_run:
                    print(f"  Step {num}: {generated[num]}")
                else:
                    step[target_field] = generated[num]
                updated_steps += 1

    if not args.dry_run and updated_steps > 0:
        RECIPES_PATH.write_text(
            json.dumps(seed_data, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )
        print(f"Saved {updated_steps} {target_field} entries to {RECIPES_PATH}.")
    elif args.dry_run:
        print(f"Dry run complete ({updated_steps} scripts previewed).")
    else:
        print("No steps updated.")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
