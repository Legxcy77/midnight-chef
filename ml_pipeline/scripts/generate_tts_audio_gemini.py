"""
MidnightChef v2.0 — Build-Time Gemini TTS Audio Generator
Pre-renders natural Thai voice clips for all recipe steps using Google AI Studio's
`gemini-3.8-flash-tts` model and encodes them to compact `.m4a` assets for 100%
offline playback in Flutter.

Personas:
- buddy -> Speaker `Mako` (เพื่อนใจดี พูดใจเย็น เป็นกันเอง)
- pro   -> Speaker `Neno` (เชฟสายเป๊ะ พูดจามีหลักการ พร้อมสอนเทคนิค)
"""

from __future__ import annotations

import argparse
import base64
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

ROOT_DIR = Path(__file__).resolve().parents[2]
RECIPES_PATH = ROOT_DIR / "flutter_app" / "assets" / "data" / "recipes_seed.json"
AUDIO_ROOT = ROOT_DIR / "flutter_app" / "assets" / "audio"
ENV_PATH = ROOT_DIR / ".env"

PERSONA_CONFIG = {
    "buddy": {
        "voice": "Mako",
        "field": "voice_script_th",
        "style_prefix": (
            "Speak in a warm, calm, friendly, reassuring Thai male buddy tone "
            "(ไม่เร่งรีบ ใจเย็น เป็นกันเอง): "
        ),
    },
    "pro": {
        "voice": "Neno",
        "field": "voice_script_pro_th",
        "style_prefix": (
            "Speak in a crisp, articulate, confident Thai male chef instructor tone "
            "(ชัดเจน มีหลักการ น่าเชื่อถือ): "
        ),
    },
}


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


def call_gemini_tts(
    text: str,
    voice_name: str,
    style_prefix: str,
    api_key: str,
    tts_model: str,
) -> tuple[bytes, str]:
    body = {
        "contents": [
            {
                "role": "user",
                "parts": [{"text": f"{style_prefix}{text}"}],
            }
        ],
        "generationConfig": {
            "responseModalities": ["AUDIO"],
            "speechConfig": {
                "voiceConfig": {
                    "prebuiltVoiceConfig": {
                        "voiceName": voice_name,
                    }
                }
            },
        },
    }

    url = (
        f"https://generativelanguage.googleapis.com/v1beta/models/"
        f"{tts_model}:generateContent?key={api_key}"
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
            with urllib.request.urlopen(req, timeout=90) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            parts = data["candidates"][0]["content"]["parts"]
            for part in parts:
                inline = part.get("inlineData")
                if inline and inline.get("data"):
                    raw_bytes = base64.b64decode(inline["data"])
                    mime = inline.get("mimeType", "audio/L16;rate=24000")
                    return raw_bytes, mime
            raise RuntimeError(f"No inline audio data in response: {data}")
        except urllib.error.HTTPError as exc:
            last_error = exc
            if exc.code in (429, 500, 503) and attempt < 5:
                wait_s = 60 if exc.code == 429 else 2 ** (attempt + 1)
                print(f"  [RETRY] HTTP {exc.code}, waiting {wait_s}s...", file=sys.stderr)
                time.sleep(wait_s)
                continue
            raise
    raise last_error or RuntimeError("Gemini TTS request failed")


def encode_to_m4a(raw_bytes: bytes, mime_type: str, out_path: Path) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    mime_lower = mime_type.lower()

    with tempfile.TemporaryDirectory() as tmpdir:
        tmp = Path(tmpdir)
        if "l16" in mime_lower or "pcm" in mime_lower:
            rate = "24000"
            for token in mime_lower.split(";"):
                token = token.strip()
                if token.startswith("rate="):
                    rate = token.split("=", 1)[1]
            in_file = tmp / "input.pcm"
            in_file.write_bytes(raw_bytes)
            cmd = [
                "ffmpeg",
                "-y",
                "-f",
                "s16le",
                "-ar",
                rate,
                "-ac",
                "1",
                "-i",
                str(in_file),
                "-c:a",
                "aac",
                "-b:a",
                "64k",
                str(out_path),
            ]
        else:
            ext = "wav" if "wav" in mime_lower else "audio"
            in_file = tmp / f"input.{ext}"
            in_file.write_bytes(raw_bytes)
            cmd = [
                "ffmpeg",
                "-y",
                "-i",
                str(in_file),
                "-c:a",
                "aac",
                "-b:a",
                "64k",
                str(out_path),
            ]
        proc = subprocess.run(cmd, capture_output=True, text=True)
        if proc.returncode != 0:
            raise RuntimeError(f"ffmpeg failed: {proc.stderr}")


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Generate offline .m4a voice clips using Gemini TTS."
    )
    parser.add_argument(
        "--persona",
        choices=["buddy", "pro", "both"],
        default="both",
        help="Which persona voice set to generate (buddy=Mako, pro=Neno).",
    )
    parser.add_argument("--recipe-id", help="Filter to a single recipe ID.")
    parser.add_argument("--step", type=int, help="Filter to a single step_number.")
    parser.add_argument(
        "--delay",
        type=float,
        default=21.0,
        help="Seconds to sleep between TTS requests (default 21s for Free Tier 3 RPM).",
    )
    parser.add_argument(
        "--overwrite",
        action="store_true",
        help="Regenerate files even if the .m4a already exists.",
    )
    args = parser.parse_args()

    load_env_file(ENV_PATH)
    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    tts_model = os.environ.get("GEMINI_TTS_MODEL", "gemini-3.8-flash-tts").strip()
    if not api_key:
        print("ERROR: GEMINI_API_KEY not set in .env or environment.", file=sys.stderr)
        return 1

    seed_data = json.loads(RECIPES_PATH.read_text(encoding="utf-8"))
    recipes = seed_data.get("recipes", [])
    if args.recipe_id:
        recipes = [r for r in recipes if r.get("id") == args.recipe_id]
    if not recipes:
        print("ERROR: No matching recipes found.", file=sys.stderr)
        return 1

    personas = ["buddy", "pro"] if args.persona == "both" else [args.persona]
    generated_count = 0

    for persona in personas:
        cfg = PERSONA_CONFIG[persona]
        for recipe in recipes:
            rid = recipe["id"]
            for step in recipe.get("steps", []):
                snum = int(step["step_number"])
                if args.step is not None and snum != args.step:
                    continue
                script = (step.get(cfg["field"]) or "").strip()
                if not script:
                    print(
                        f"[SKIP] {rid} step {snum} ({persona}): missing {cfg['field']}",
                        file=sys.stderr,
                    )
                    continue

                out_file = AUDIO_ROOT / persona / f"{rid}_step_{snum}.m4a"
                if out_file.exists() and not args.overwrite:
                    print(f"[SKIP] {out_file.name} already exists.")
                    continue

                print(
                    f"[TTS] {persona} ({cfg['voice']}) -> {rid} step {snum} via {tts_model}..."
                )
                try:
                    raw_bytes, mime = call_gemini_tts(
                        text=script,
                        voice_name=cfg["voice"],
                        style_prefix=cfg["style_prefix"],
                        api_key=api_key,
                        tts_model=tts_model,
                    )
                except urllib.error.HTTPError as exc:
                    detail = exc.read().decode("utf-8", errors="replace")
                    print(
                        f"HTTP {exc.code} for {rid} step {snum}: {detail}",
                        file=sys.stderr,
                    )
                    return 1

                encode_to_m4a(raw_bytes, mime, out_file)
                kb = out_file.stat().st_size / 1024
                print(f"  -> Saved {out_file.relative_to(ROOT_DIR)} ({kb:.1f} KB)")
                generated_count += 1
                if args.delay > 0:
                    time.sleep(args.delay)

    print(f"Done. Generated {generated_count} audio clip(s).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
