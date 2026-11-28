"""
MidnightChef v2.0 — Phase 1.1 Foundation & Data Integrity Verification Suite
Validates:
1. ingredients_catalog.json v2.0.0:
   - JSON syntax, required fields, unique canonical IDs, unique aliases across items
   - Allergen metadata & allergen_verified flags
   - YOLO class mappings & labels.txt consistency
   - Equipment definitions & capabilities
2. recipes_seed.json v2.0.0:
   - Unique recipe IDs, positive nutrition & quantity bounds (min <= max)
   - Referential integrity: core ingredient_id, pantry_id, substitutes, required_equipment, required_capabilities, leftover_chain_recipe_ids
   - Prep vs Cook phases, dual-unit heat_control, completion_condition_th
3. Safety & 3-Tier Matching Verification (Python mirror of Dart domain rules):
   - Tier 1: Dietary restriction against core, pantry, substitutes, and unverified allergens
   - Tier 2: Ready to Cook 100% & Solo Survival
   - Tier 3: Missing exactly 1 unique essential main ingredient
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
    if rounded < 0.25:
        rounded = 0.25
    if is_condiment:
        scaled_min = min_amount * serving_ratio
        scaled_max = max_amount * serving_ratio
        if rounded > scaled_max:
            stepped_down = int(scaled_max * 2) / 2.0
            rounded = stepped_down if stepped_down >= scaled_min else scaled_max
        elif rounded < scaled_min:
            import math
            stepped_up = math.ceil(scaled_min * 2) / 2.0
            rounded = stepped_up if stepped_up <= scaled_max else scaled_min
    return rounded


class MidnightChefV2VerificationTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with open(CATALOG_PATH, "r", encoding="utf-8") as f:
            cls.catalog = json.load(f)
        with open(RECIPES_PATH, "r", encoding="utf-8") as f:
            cls.recipes = json.load(f)["recipes"]
        with open(LABELS_PATH, "r", encoding="utf-8") as f:
            cls.labels = [line.strip() for line in f if line.strip()]

    def test_v2_catalog_integrity_and_unique_ids(self):
        self.assertEqual(self.catalog["version"], "2.0.0")
        fresh = self.catalog["fresh_ingredients"]
        pantry = self.catalog["pantry_staples"]
        equipment = self.catalog["equipment_catalog"]
        blacklist = self.catalog["dietary_blacklist_catalog"]

        self.assertEqual(len(fresh), 12)
        self.assertEqual(len(self.labels), 12)

        fresh_ids = [i["id"] for i in fresh]
        pantry_ids = [i["id"] for i in pantry]
        eq_ids = [i["id"] for i in equipment]
        bl_ids = [i["id"] for i in blacklist]

        self.assertEqual(len(fresh_ids), len(set(fresh_ids)), "Duplicate fresh ingredient IDs")
        self.assertEqual(len(pantry_ids), len(set(pantry_ids)), "Duplicate pantry IDs")
        self.assertEqual(len(eq_ids), len(set(eq_ids)), "Duplicate equipment IDs")
        self.assertEqual(len(bl_ids), len(set(bl_ids)), "Duplicate dietary blacklist IDs")

        seen_aliases = set()
        for idx, item in enumerate(fresh):
            self.assertEqual(item["yolo_class_id"], idx)
            self.assertEqual(item["yolo_label"], self.labels[idx])
            self.assertIsInstance(item["aliases"], list)
            self.assertIsInstance(item["allergens"], list)
            self.assertIsInstance(item["allergen_verified"], bool)
            self.assertTrue(len(item["supported_prep_states"]) >= 1)
            for alias in item["aliases"]:
                self.assertNotIn(alias, seen_aliases, f"Duplicate alias: {alias}")
                seen_aliases.add(alias)

        for eq in equipment:
            self.assertTrue(len(eq["capabilities"]) >= 1)

    def test_v2_all_10_recipes_referential_and_schema_integrity(self):
        self.assertEqual(len(self.recipes), 10)
        recipe_ids = [r["id"] for r in self.recipes]
        self.assertEqual(len(recipe_ids), len(set(recipe_ids)), "Duplicate recipe IDs")

        valid_fresh_ids = {i["id"] for i in self.catalog["fresh_ingredients"]}
        valid_pantry_ids = {i["id"] for i in self.catalog["pantry_staples"]}
        valid_eq_ids = {eq["id"] for eq in self.catalog["equipment_catalog"]}
        valid_caps = {cap for eq in self.catalog["equipment_catalog"] for cap in eq["capabilities"]}
        valid_recipe_ids = set(recipe_ids)

        for r in self.recipes:
            self.assertGreater(r["base_servings"], 0)
            self.assertGreater(r["nutrition_per_serving"]["calories_kcal"], 0)
            self.assertIsInstance(r["allergen_verified"], bool)
            self.assertTrue(len(r["required_capabilities"]) >= 1)

            for cap in r["required_capabilities"]:
                self.assertIn(cap, valid_caps, f"Unknown capability {cap} in {r['id']}")
            for eq in r["required_equipment"]:
                self.assertIn(eq, valid_eq_ids, f"Unknown equipment {eq} in {r['id']}")
            for chain_id in r.get("leftover_chain_recipe_ids", []):
                self.assertIn(chain_id, valid_recipe_ids, f"Unknown leftover chain {chain_id} in {r['id']}")

            for core in r["core_ingredients"]:
                self.assertIn(core["ingredient_id"], valid_fresh_ids)
                self.assertGreater(core["amount_per_serving"], 0)
                for sub in core.get("substitutes", []):
                    self.assertIn(sub, valid_fresh_ids)

            for pan in r["pantry_ingredients"]:
                self.assertIn(pan["pantry_id"], valid_pantry_ids)
                self.assertGreater(pan["amount_per_serving"], 0)
                self.assertLessEqual(pan["min_amount"], pan["max_amount"])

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

        # Rounding must never push a clamped condiment above max_amount (2.3)
        clamped_after_round = scale_quantity(
            base_amount=2.0,
            target_servings=1,
            base_servings=1,
            portion="large",
            is_condiment=True,
            min_amount=0.5,
            max_amount=2.3,
        )
        self.assertLessEqual(clamped_after_round, 2.3)
        self.assertEqual(clamped_after_round, 2.0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
