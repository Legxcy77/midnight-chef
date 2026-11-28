import 'package:flutter/material.dart';
import '../../core/utils/kitchen_scaler.dart';
import '../../domain/models/recipe_models.dart';
import '../../domain/services/recipe_matching_service.dart';
import 'cooking_mode_screen.dart';

class RecipeDetailScreen extends StatefulWidget {
  final RecipeMatchResult matchResult;
  final IngredientsCatalog catalog;
  final List<Recipe> allRecipes;

  const RecipeDetailScreen({
    super.key,
    required this.matchResult,
    required this.catalog,
    required this.allRecipes,
  });

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  int _servings = 1;

  @override
  Widget build(BuildContext context) {
    final recipe = widget.matchResult.recipe;
    final scaledNut = KitchenScaler.calculateScaledNutrition(
      recipe.nutritionPerServing,
      _servings,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(recipe.nameTh),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Subtitle & Badges
          Text(
            recipe.subtitleTh,
            style: const TextStyle(fontSize: 15, color: Colors.white70),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Chip(
                backgroundColor: const Color(0xFF27272A),
                label: Text(
                  '⏱️ รวม ${recipe.prepTimeMinutes + recipe.cookTimeMinutes} นาที',
                ),
              ),
              if (recipe.isOnePan)
                const Chip(
                  backgroundColor: Color(0xFF065F46),
                  label: Text('🍳 กระทะเดียว/ล้างน้อย'),
                ),
              ...recipe.tags.map(
                (t) => Chip(
                  backgroundColor: const Color(0xFF27272A),
                  label: Text('#$t'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Serving Scaler & Dynamic Calorie Calculator Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF27272A),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFF97316).withOpacity(0.5)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '🍽️ ปรับสัดส่วนตามจำนวนจาน:',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
                          padding: const EdgeInsets.symmetric(horizontal: 14),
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
                const Divider(height: 24, color: Colors.white12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _NutritionPill(
                      label: 'พลังงานรวม',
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

          // Core Ingredients Section
          const SizedBox(height: 24),
          const Text(
            '🥩 วัตถุดิบสดที่ใช้ (คำนวณตามจำนวนจานแล้ว)',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          ...recipe.coreIngredients.map((ing) {
            final formattedAmount = KitchenScaler.formatKitchenAmount(
              baseAmount: ing.amountPerServing,
              targetServings: _servings,
              baseServings: recipe.baseServings,
              unitTh: ing.unitTh,
            );
            final bool isMissing = widget.matchResult.missingEssentialIds
                .contains(ing.ingredientId);
            final String? subUsedId =
                widget.matchResult.usedSubstitutes[ing.ingredientId];
            final subItem = subUsedId != null
                ? widget.catalog.findFreshById(subUsedId)
                : null;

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
                title: Text(
                  '${ing.nameTh} — $formattedAmount',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: isMissing
                    ? const Text(
                        'ขาดวัตถุดิบนี้ 1 อย่าง (แวะซื้อเพิ่มหรือหาของทดแทน)',
                        style: TextStyle(color: Color(0xFFFBBF24)),
                      )
                    : (subItem != null
                        ? Text(
                            '🔄 ใช้ "${subItem.nameTh}" ที่คุณมีแทนได้เลย',
                            style: const TextStyle(color: Color(0xFF34D399)),
                          )
                        : (!ing.isEssential
                            ? const Text('ใส่หรือไม่ใส่ก็ได้ (Optional)')
                            : null)),
              ),
            );
          }),

          // Pantry Seasonings Section (Real Kitchen Spoon Units)
          const SizedBox(height: 20),
          const Text(
            '🧂 เครื่องปรุงติดบ้าน (ตวงด้วยช้อนกินข้าว/ช้อนชา)',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          ...recipe.pantryIngredients.map((pantry) {
            final formattedAmount = KitchenScaler.formatKitchenAmount(
              baseAmount: pantry.amountPerServing,
              targetServings: _servings,
              baseServings: recipe.baseServings,
              unitTh: pantry.unitTh,
            );
            return Card(
              color: const Color(0xFF27272A),
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(
                  Icons.spoon,
                  color: Color(0xFFF97316),
                ),
                title: Text(
                  '${pantry.nameTh}: $formattedAmount',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: pantry.visualMeasurementHintTh.isNotEmpty
                    ? Text(
                        '💡 วิธีตวง: ${pantry.visualMeasurementHintTh}',
                        style: const TextStyle(color: Colors.white70),
                      )
                    : null,
              ),
            );
          }),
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
              icon: const Icon(Icons.local_fire_department, size: 26),
              label: Text(
                'เริ่มโหมดจับมือทำทีละขั้นตอน (${recipe.steps.length} ขั้นตอน)',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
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
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Colors.white60),
        ),
      ],
    );
  }
}

