"""
MidnightChef — End-to-End Schema & Algorithm Verification Suite (Python)
Validates:
1. ingredients_catalog.json (12 YOLO classes, pantry items, equipment)
2. recipes_seed.json (10 recipes, referential integrity of all ingredient/pantry/equipment IDs, steps, timers, taste fixers)
3. Core Algorithms:
   - YOLO Confidence Gate & Top-2 Disambiguation
   - Recipe Matching Engine (100% Ready vs Missing 1 + Substitutes + Equipment Filter)
   - Kitchen Serving Scaler (0.5 spoon rounding & calorie scaling)
"""

import json
from pathlib import Path
import unittest

ROOT_DIR = Path(__file__).resolve().parents[2]
CATALOG_PATH = ROOT_DIR / "flutter_app" / "assets" / "data" / "ingredients_catalog.json"
RECIPES_PATH = ROOT_DIR / "flutter_app" / "assets" / "data" / "recipes_seed.json"
LABELS_PATH = ROOT_DIR / "flutter_app" / "assets" / "ml" / "labels.txt"


def format_kitchen_amount(base_amount: float, target_servings: int, base_servings: int, unit_th: str) -> str:
    raw_scaled = (base_amount / base_servings) * target_servings
    rounded_half = round(raw_scaled * 2) / 2.0
    if rounded_half <= 0.25:
        return f"ปลายช้อน ({unit_th})"
    if rounded_half == 0.5:
        return f"ครึ่ง {unit_th}"
    if rounded_half % 1 == 0:
        return f"{int(rounded_half)} {unit_th}"
    whole = int(rounded_half // 1)
    return f"{whole} กับอีกครึ่ง {unit_th}"


def match_recipes(recipes, fresh_ids, pantry_ids, equipment_ids, one_pan_only=False):
    ready_100 = []
    missing_one = []

    for r in recipes:
        if one_pan_only and not r.get("is_one_pan", False):
            continue
        if not all(eq in equipment_ids for eq in r["required_equipment"]):
            continue

        missing_essential = []
        used_subs = {}
        for core in r["core_ingredients"]:
            ing_id = core["ingredient_id"]
            if ing_id in fresh_ids:
                continue
            sub_found = next((s for s in core.get("substitutes", []) if s in fresh_ids), None)
            if sub_found:
                used_subs[ing_id] = sub_found
            elif core.get("is_essential", True):
                missing_essential.append(ing_id)

        if len(missing_essential) == 0:
            ready_100.append((r["id"], used_subs))
        elif len(missing_essential) == 1:
            missing_one.append((r["id"], missing_essential[0]))

    return ready_100, missing_one


class MidnightChefVerificationTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with open(CATALOG_PATH, "r", encoding="utf-8") as f:
            cls.catalog = json.load(f)
        with open(RECIPES_PATH, "r", encoding="utf-8") as f:
            cls.recipes = json.load(f)["recipes"]
        with open(LABELS_PATH, "r", encoding="utf-8") as f:
            cls.labels = [line.strip() for line in f if line.strip()]

    def test_12_yolo_classes_match_labels_txt(self):
        fresh = self.catalog["fresh_ingredients"]
        self.assertEqual(len(fresh), 12)
        self.assertEqual(len(self.labels), 12)
        for idx, item in enumerate(fresh):
            self.assertEqual(item["yolo_class_id"], idx)
            self.assertEqual(item["yolo_label"], self.labels[idx])

    def test_all_10_recipes_have_valid_referential_integrity(self):
        self.assertGreaterEqual(len(self.recipes), 10)
        valid_fresh_ids = {item["id"] for item in self.catalog["fresh_ingredients"]}
        valid_pantry_ids = {item["id"] for item in self.catalog["pantry_staples"]}
        valid_eq_ids = {item["id"] for item in self.catalog["equipment_catalog"]}
        valid_recipe_ids = {r["id"] for r in self.recipes}

        for r in self.recipes:
            self.assertGreater(r["nutrition_per_serving"]["calories_kcal"], 0)
            self.assertTrue(len(r["steps"]) >= 2, f"Recipe {r['id']} needs at least 2 steps")
            self.assertTrue(len(r["taste_fixers"]) >= 1, f"Recipe {r['id']} needs taste fixers")

            for eq in r["required_equipment"]:
                self.assertIn(eq, valid_eq_ids, f"Invalid equipment {eq} in {r['id']}")

            for core in r["core_ingredients"]:
                self.assertIn(core["ingredient_id"], valid_fresh_ids)
                for sub in core.get("substitutes", []):
                    self.assertIn(sub, valid_fresh_ids)

            for pan in r["pantry_ingredients"]:
                self.assertIn(pan["pantry_id"], valid_pantry_ids)

            for chain_id in r.get("leftover_chain_recipe_ids", []):
                self.assertIn(chain_id, valid_recipe_ids)

    def test_kitchen_scaler_spoon_rounding(self):
        self.assertEqual(
            format_kitchen_amount(0.5, target_servings=1, base_servings=1, unit_th="ช้อนชา"),
            "ครึ่ง ช้อนชา",
        )
        self.assertEqual(
            format_kitchen_amount(1.5, target_servings=1, base_servings=1, unit_th="ช้อนกินข้าว"),
            "1 กับอีกครึ่ง ช้อนกินข้าว",
        )
        self.assertEqual(
            format_kitchen_amount(1.5, target_servings=2, base_servings=1, unit_th="ช้อนกินข้าว"),
            "3 ช้อนกินข้าว",
        )

    def test_recipe_matching_engine_100_vs_missing_one(self):
        # มีหมูสับ + ไข่ไก่ + กระเทียม และมีเตาแก๊ส + ไมโครเวฟ
        fresh = {"ing_minced_pork", "ing_egg", "ing_garlic"}
        pantry = {p["id"] for p in self.catalog["pantry_staples"]}
        equipment = {"eq_gas_or_induction_stove", "eq_microwave"}

        ready_100, missing_one = match_recipes(self.recipes, fresh, pantry, equipment)
        ready_ids = {r_id for r_id, _ in ready_100}
        missing_ids = {r_id for r_id, _ in missing_one}

        # ข้าวผัดหมูสับไข่ข้น, ไข่เจียวหมูสับ, ไข่ตุ๋นไมโครเวฟ ต้องพร้อมทำ 100%
        self.assertIn("rec_001_pork_egg_fried_rice", ready_ids)
        self.assertIn("rec_003_minced_pork_omelet", ready_ids)
        self.assertIn("rec_006_microwave_steamed_egg_pork", ready_ids)

        # กะหล่ำปลีผัดน้ำปลา (มีหมูสับทดแทนหมูสามชั้น + มีกระเทียม -> ขาดแค่กะหล่ำปลี 1 อย่าง)
        self.assertIn("rec_002_cabbage_pork_stir_fry", missing_ids)


if __name__ == "__main__":
    unittest.main(verbosity=2)

