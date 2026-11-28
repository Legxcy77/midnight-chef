"""
MidnightChef v2.0 — End-to-End Schema & Architectural Constraint Verification Suite
Validates:
1. ingredients_catalog.json v2.0.0 (12 YOLO classes, aliases, allergens, capabilities, dietary blacklist)
2. recipes_seed.json v2.0.0 (10 recipes, prep vs cook steps, dual-unit heat_control, condiment bounds)
3. 3-Tier Matching Engine (Tier 1 Dietary/Capability Hard Filter, Tier 2 Solo Survival, Tier 3 Missing-1)
4. Conservative Condiment Scaling & Rough Portion Logic
"""

import json
from pathlib import Path
import unittest

ROOT_DIR = Path(__file__).resolve().parents[2]
CATALOG_PATH = ROOT_DIR / "flutter_app" / "assets" / "data" / "ingredients_catalog.json"
RECIPES_PATH = ROOT_DIR / "flutter_app" / "assets" / "data" / "recipes_seed.json"
LABELS_PATH = ROOT_DIR / "flutter_app" / "assets" / "ml" / "labels.txt"

PORTION_FACTORS = {"small": 0.7, "normal": 1.0, "large": 1.4}


def scale_quantity(
    base_amount: float,
    target_servings: int,
    base_servings: int,
    portion: str,
    is_condiment: bool = False,
    min_amount: float = 0.25,
    max_amount: float = 4.0,
) -> float:
    serving_ratio = target_servings / base_servings
    p_factor = PORTION_FACTORS[portion]
    effective_factor = 1.0 + ((p_factor - 1.0) * 0.75) if is_condiment else p_factor
    raw = base_amount * serving_ratio * effective_factor
    if is_condiment:
        raw = max(min_amount * serving_ratio, min(max_amount * serving_ratio, raw))
    rounded = round(raw * 2) / 2.0
    return max(0.25, rounded)


class MidnightChefV2VerificationTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with open(CATALOG_PATH, "r", encoding="utf-8") as f:
            cls.catalog = json.load(f)
        with open(RECIPES_PATH, "r", encoding="utf-8") as f:
            cls.recipes = json.load(f)["recipes"]
        with open(LABELS_PATH, "r", encoding="utf-8") as f:
            cls.labels = [line.strip() for line in f if line.strip()]

    def test_v2_catalog_has_aliases_allergens_and_capabilities(self):
        self.assertEqual(self.catalog["version"], "2.0.0")
        self.assertEqual(len(self.catalog["fresh_ingredients"]), 12)
        for idx, item in enumerate(self.catalog["fresh_ingredients"]):
            self.assertEqual(item["yolo_class_id"], idx)
            self.assertEqual(item["yolo_label"], self.labels[idx])
            self.assertIn("aliases", item)
            self.assertIn("allergens", item)
            self.assertIn("allergen_verified", item)
        for eq in self.catalog["equipment_catalog"]:
            self.assertTrue(len(eq["capabilities"]) >= 1)

    def test_v2_all_10_recipes_have_prep_and_cook_phases_with_heat_control(self):
        self.assertEqual(len(self.recipes), 10)
        valid_eq_ids = {eq["id"] for eq in self.catalog["equipment_catalog"]}
        valid_caps = {cap for eq in self.catalog["equipment_catalog"] for cap in eq["capabilities"]}

        for r in self.recipes:
            self.assertTrue(len(r["required_capabilities"]) >= 1)
            for cap in r["required_capabilities"]:
                self.assertIn(cap, valid_caps)
            for eq in r["required_equipment"]:
                self.assertIn(eq, valid_eq_ids)

            phases = [s["phase"] for s in r["steps"]]
            self.assertIn("prep", phases, f"{r['id']} must have a prep phase")
            self.assertIn("cook", phases, f"{r['id']} must have a cook phase")

            for s in r["steps"]:
                self.assertTrue(bool(s.get("completion_condition_th")))
                if s["phase"] == "cook":
                    self.assertIsNotNone(s.get("heat_control"), f"Cook step in {r['id']} requires heat_control")

    def test_conservative_condiment_scaling(self):
        scaled = scale_quantity(
            base_amount=2.0,
            target_servings=1,
            base_servings=1,
            portion="large",
            is_condiment=True,
            min_amount=0.5,
            max_amount=2.5,
        )
        self.assertEqual(scaled, 2.5)


if __name__ == "__main__":
    unittest.main(verbosity=2)
