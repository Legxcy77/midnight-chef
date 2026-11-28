import 'package:flutter/material.dart';
import '../../core/utils/kitchen_scaler.dart';
import '../../domain/models/recipe_models.dart';
import '../../domain/services/recipe_matching_service.dart';
import 'cooking_mode_screen.dart';

class RecipeDetailScreen extends StatefulWidget {
  final RecipeMatch matchResult;
  final IngredientsCatalog catalog;
  final List<Recipe> allRecipes;
  final List<KitchenIngredient> confirmedIngredients;

  const RecipeDetailScreen({
    super.key,
    required this.matchResult,
    required this.catalog,
    required this.allRecipes,
    required this.confirmedIngredients,
  });

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  int _servings = 1;
  RoughPortion _condimentPortion = RoughPortion.normal;

  RoughPortion _portionForIngredient(String ingredientId) {
    for (final item in widget.confirmedIngredients) {
      if (item.canonicalId == ingredientId) return item.portion;
    }
    return RoughPortion.normal;
  }

  @override
  Widget build(BuildContext context) {
    final recipe = widget.matchResult.recipe;
    final scaledNut = KitchenScaler.calculateScaledNutrition(
      recipe.nutritionPerServing,
      _servings,
      overallPortion: _condimentPortion,
    );

    final prepSteps = recipe.steps.where((s) => s.isPrepPhase).toList();
    final cookSteps = recipe.steps.where((s) => !s.isPrepPhase).toList();
    final totalMinutes = recipe.prepTimeMinutes + recipe.cookTimeMinutes;

    return Scaffold(
      appBar: AppBar(title: Text(recipe.nameTh)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            recipe.subtitleTh,
            style: const TextStyle(fontSize: 15, color: Colors.white70),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                avatar: const Icon(Icons.schedule, size: 16),
                label: Text('รวม $totalMinutes นาที'),
              ),
              if (widget.matchResult.isSoloSurvival)
                const Chip(
                  backgroundColor: Color(0xFF065F46),
                  avatar: Icon(Icons.person, size: 16),
                  label: Text('Solo Survival'),
                ),
              if (recipe.isOnePan)
                const Chip(
                  avatar: Icon(Icons.soup_kitchen_outlined, size: 16),
                  label: Text('กระทะเดียว'),
                ),
              ...recipe.leftoverTags.map(
                (t) => Chip(
                  avatar: const Icon(Icons.recycling, size: 16),
                  label: Text(t),
                ),
              ),
              ...recipe.tags.map((t) => Chip(label: Text('#$t'))),
            ],
          ),
          const SizedBox(height: 12),

          // Safety Disclaimer
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: Color(0xFFFCA5A5),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'โปรดตรวจสอบฉลากเครื่องปรุงจริงทุกครั้งก่อนใช้ (ปริมาณและโภชนาการเป็นค่าประมาณการเบื้องต้น)',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFFFCA5A5)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Required Equipment Section
          const Text(
            'อุปกรณ์ที่ใช้',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: recipe.requiredEquipment.map((eqId) {
              final eq = widget.catalog.findEquipmentById(eqId);
              return Chip(
                avatar: const Icon(Icons.kitchen_outlined, size: 16),
                label: Text(eq?.nameTh ?? eqId),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // Serving & Rough Portion Scaler
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF27272A),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFF97316).withOpacity(0.5),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'จำนวนจาน:',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      children: [
                        IconButton.filledTonal(
                          onPressed: _servings > 1
                              ? () => setState(() => _servings--)
                              : null,
                          icon: const Icon(Icons.remove),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            '$_servings จาน',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFF97316),
                            ),
                          ),
                        ),
                        IconButton.filledTonal(
                          onPressed: _servings < 4
                              ? () => setState(() => _servings++)
                              : null,
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: RoughPortion.values.map((p) {
                    return ChoiceChip(
                      selected: _condimentPortion == p,
                      label: Text('เครื่องปรุง: ${p.labelTh}'),
                      onSelected: (_) => setState(() => _condimentPortion = p),
                    );
                  }).toList(),
                ),
                const Divider(height: 24, color: Colors.white12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _NutritionPill(
                      label: 'พลังงานประมาณ',
                      value: '${scaledNut.totalCalories} kcal',
                      color: const Color(0xFFF97316),
                    ),
                    _NutritionPill(
                      label: 'โปรตีน',
                      value: '${scaledNut.totalProteinG} g',
                      color: const Color(0xFF10B981),
                    ),
                    _NutritionPill(
                      label: 'คาร์บ',
                      value: '${scaledNut.totalCarbsG} g',
                      color: Colors.amber,
                    ),
                    _NutritionPill(
                      label: 'ไขมัน',
                      value: '${scaledNut.totalFatG} g',
                      color: Colors.pinkAccent,
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          const Text(
            'วัตถุดิบหลักและตัวเลือกเพิ่มเติม',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ...recipe.coreIngredients.map((ing) {
            final portion = _portionForIngredient(ing.ingredientId);
            final formattedAmount = KitchenScaler.formatKitchenAmount(
              baseAmount: ing.amountPerServing,
              targetServings: _servings,
              baseServings: recipe.baseServings,
              unitTh: ing.unitTh,
              portion: portion,
              isCondiment: false,
            );
            final isMissing = widget.matchResult.missingEssentialIds
                .contains(ing.ingredientId);
            final subId = widget.matchResult.usedSubstitutes[ing.ingredientId];
            final subName =
                subId != null ? widget.catalog.findFreshById(subId)?.nameTh : null;

            return Card(
              color: const Color(0xFF27272A),
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(
                  isMissing ? Icons.warning_amber_rounded : Icons.check_circle,
                  color: isMissing
                      ? const Color(0xFFF59E0B)
                      : const Color(0xFF10B981),
                ),
                title: Text('${ing.nameTh} — $formattedAmount'),
                subtitle: Text(
                  isMissing
                      ? 'ขาดวัตถุดิบหลักนี้ (1 อย่างที่ต้องเพิ่ม)'
                      : (subName != null
                          ? 'ใช้ $subName ทดแทนได้ (${portion.labelTh})'
                          : '${ing.isEssential ? "จำเป็น" : "ไม่จำเป็น (Optional)"} · ปริมาณ: ${portion.labelTh}'),
                ),
              ),
            );
          }),

          const SizedBox(height: 20),
          const Text(
            'เครื่องปรุงติดบ้าน',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ...recipe.pantryIngredients.map((pantry) {
            final formattedAmount = KitchenScaler.formatKitchenAmount(
              baseAmount: pantry.amountPerServing,
              targetServings: _servings,
              baseServings: recipe.baseServings,
              unitTh: pantry.unitTh,
              portion: _condimentPortion,
              isCondiment: pantry.isCondiment,
              minAmount: pantry.minAmount,
              maxAmount: pantry.maxAmount,
            );
            return Card(
              color: const Color(0xFF27272A),
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.restaurant, color: Color(0xFFF97316)),
                title: Text('${pantry.nameTh}: $formattedAmount'),
                subtitle: pantry.visualMeasurementHintTh.isNotEmpty
                    ? Text('วิธีตวง: ${pantry.visualMeasurementHintTh}')
                    : null,
              ),
            );
          }),

          // Prep vs Cook Instructions Preview
          if (prepSteps.isNotEmpty || cookSteps.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text(
              'ภาพรวมขั้นตอนเตรียมของ & ทำอาหาร',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...prepSteps.map(
              (s) => ListTile(
                dense: true,
                leading: const Icon(Icons.content_cut, color: Color(0xFF3B82F6)),
                title: Text('เตรียมของ: ${s.titleTh}'),
                subtitle: Text(s.instructionTh),
              ),
            ),
            ...cookSteps.map(
              (s) => ListTile(
                dense: true,
                leading: const Icon(
                  Icons.local_fire_department_outlined,
                  color: Color(0xFFF97316),
                ),
                title: Text('ทำอาหาร: ${s.titleTh}'),
                subtitle: Text(s.instructionTh),
              ),
            ),
          ],
          const SizedBox(height: 32),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            height: 60,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF97316),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CookingModeScreen(
                      recipe: recipe,
                      servings: _servings,
                      allRecipes: widget.allRecipes,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.local_fire_department),
              label: Text(
                'เริ่มโหมดเตรียมของ (${prepSteps.length}) + ทำอาหาร (${cookSteps.length})',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NutritionPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _NutritionPill({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.white60)),
      ],
    );
  }
}
