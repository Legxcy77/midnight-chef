import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/kitchen_scaler.dart';
import '../../domain/models/recipe_models.dart';
import '../../domain/services/recipe_matching_service.dart';
import 'cooking_mode_screen.dart';

/// Recipe Detail & Kitchen Scaler screen matching Figma `06 Recipe Detail (1:7)`.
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
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('รายละเอียดเมนู', style: AppTypography.titleMedium),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, size: 28),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          // 1. Hero Dish Visual Frame (with subtle carousel dots)
          Container(
            height: 204,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF3A3531), Color(0xFF1B1917)],
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  recipe.isOnePan
                      ? Icons.local_fire_department_outlined
                      : Icons.soup_kitchen_outlined,
                  size: 72,
                  color: Colors.white.withValues(alpha: 0.24),
                ),
                Positioned(
                  bottom: 14,
                  left: 16,
                  right: 16,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 18,
                        height: 6,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.35),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.35),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 2. Title + Match Status + 3-Item Inline Metadata
          Text(recipe.nameTh, style: AppTypography.headlineLarge),
          const SizedBox(height: 6),
          Text(
            widget.matchResult.tier == MatchTier.readyToCook
                ? 'ครบทุกอย่างในตู้เย็น · มีโหมดเสียงเชฟเพื่อนซี้'
                : 'ขาดวัตถุดิบหลัก 1 อย่าง · มีโหมดเสียงเชฟเพื่อนซี้',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: widget.matchResult.tier == MatchTier.readyToCook
                  ? AppColors.readyGreen
                  : AppColors.heatAmber,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _InlineMeta(label: 'เวลา: $totalMinutes นาที'),
              const SizedBox(width: 16),
              _InlineMeta(
                label: recipe.isOnePan ? 'อุปกรณ์: 1 กระทะ' : 'ทำง่ายมือใหม่',
              ),
              const SizedBox(width: 16),
              _InlineMeta(label: '${scaledNut.totalCalories} kcal'),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            recipe.subtitleTh,
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 14),

          // Equipment Chips (no emojis)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (widget.matchResult.isSoloSurvival)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.readyGreenBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Solo Survival',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.readyGreen,
                    ),
                  ),
                ),
              ...recipe.requiredEquipment.map((eqId) {
                final eq = widget.catalog.findEquipmentById(eqId);
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    eq?.nameTh ?? eqId,
                    style: AppTypography.labelBold.copyWith(fontSize: 11.5),
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 14),

          // Safety Disclaimer
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.alertCoralBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.alertCoralBorder.withValues(alpha: 0.4),
              ),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.shield_outlined, size: 18, color: AppColors.alertCoral),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'โปรดตรวจสอบฉลากเครื่องปรุงจริงทุกครั้งก่อนใช้ (ปริมาณและโภชนาการเป็นค่าประมาณการเบื้องต้น)',
                    style: TextStyle(fontSize: 12, color: AppColors.alertCoral),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 14),

          // 3. Ingredients Header + Serving Scaler (- 1 จาน +)
          Row(
            children: [
              const Expanded(
                child: Text('วัตถุดิบที่ต้องใช้', style: AppTypography.titleMedium),
              ),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _servings > 1
                          ? () => setState(() => _servings--)
                          : null,
                      icon: const Icon(Icons.remove, size: 16),
                    ),
                    Text(
                      '$_servings จาน',
                      style: AppTypography.labelBold,
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _servings < 6
                          ? () => setState(() => _servings++)
                          : null,
                      icon: const Icon(Icons.add, size: 16),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Condiment Portion Scale Toggle
          Wrap(
            spacing: 8,
            children: RoughPortion.values.map((p) {
              return ChoiceChip(
                selected: _condimentPortion == p,
                label: Text('รสชาติ: ${p.labelTh}'),
                onSelected: (_) => setState(() => _condimentPortion = p),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),

          // Fresh Core Ingredients
          ...recipe.coreIngredients.map((core) {
            final displayAmount = KitchenScaler.formatKitchenAmount(
              baseAmount: core.amountPerServing,
              targetServings: _servings,
              baseServings: recipe.baseServings,
              unitTh: core.unitTh,
              portion: _portionForIngredient(core.ingredientId),
            );
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '•  ${core.nameTh}',
                      style: AppTypography.bodyMedium,
                    ),
                  ),
                  Text(
                    displayAmount,
                    style: AppTypography.labelBold,
                  ),
                ],
              ),
            );
          }),

          // Pantry Ingredients + Visual Measurement Hint
          if (recipe.pantryIngredients.isNotEmpty) ...[
            const SizedBox(height: 6),
            const Text('เครื่องปรุงติดบ้าน', style: AppTypography.bodySmall),
            const SizedBox(height: 8),
            ...recipe.pantryIngredients.map((pan) {
              final displayAmount = KitchenScaler.formatKitchenAmount(
                baseAmount: pan.amountPerServing,
                targetServings: _servings,
                baseServings: recipe.baseServings,
                unitTh: pan.unitTh,
                portion: _condimentPortion,
                isCondiment: pan.isCondiment,
                minAmount: pan.minAmount,
                maxAmount: pan.maxAmount,
              );
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '•  ${pan.nameTh}',
                            style: AppTypography.bodyMedium,
                          ),
                        ),
                        Text(
                          displayAmount,
                          style: AppTypography.labelBold,
                        ),
                      ],
                    ),
                    if (pan.visualMeasurementHintTh.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 14, top: 2),
                        child: Text(
                          pan.visualMeasurementHintTh,
                          style: AppTypography.bodySmall,
                        ),
                      ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          decoration: const BoxDecoration(
            color: AppColors.background,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: FilledButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CookingModeScreen(
                    recipe: recipe,
                    servings: _servings,
                    allRecipes: widget.allRecipes,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              'เริ่มโหมดเตรียมของ (${prepSteps.length}) + ทำอาหาร (${cookSteps.length})',
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineMeta extends StatelessWidget {
  const _InlineMeta({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: AppTypography.labelBold.copyWith(color: AppColors.inkSecondary),
    );
  }
}
