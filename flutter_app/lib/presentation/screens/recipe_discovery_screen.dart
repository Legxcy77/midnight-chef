import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/models/recipe_models.dart';
import '../../domain/services/recipe_matching_service.dart';
import '../providers/app_providers.dart';
import 'ingredient_confirm_screen.dart';
import 'manual_ingredient_input_screen.dart';
import 'my_kitchen_screen.dart';
import 'recipe_detail_screen.dart';

class RecipeDiscoveryScreen extends ConsumerWidget {
  const RecipeDiscoveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogAsync = ref.watch(catalogProvider);
    final recipesAsync = ref.watch(allRecipesProvider);
    final profileAsync = ref.watch(kitchenProfileProvider);
    final matchesAsync = ref.watch(matchedRecipesProvider);
    final confirmedIngredients = ref.watch(confirmedIngredientsProvider);

    final onePanOnly = ref.watch(filterOnePanOnlyProvider);
    final soloOnly = ref.watch(filterSoloSurvivalOnlyProvider);
    final maxDuration = ref.watch(filterMaxDurationMinutesProvider);
    final selectedLeftoverTag = ref.watch(filterLeftoverTagProvider);

    if (catalogAsync.isLoading ||
        recipesAsync.isLoading ||
        profileAsync.isLoading ||
        matchesAsync.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (catalogAsync.hasError ||
        recipesAsync.hasError ||
        profileAsync.hasError ||
        matchesAsync.hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('MidnightChef')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 40, color: Color(0xFFEF4444)),
              const SizedBox(height: 12),
              const Text('ไม่สามารถโหลดข้อมูลสูตรอาหารได้'),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  ref.invalidate(catalogProvider);
                  ref.invalidate(allRecipesProvider);
                  ref.invalidate(kitchenProfileProvider);
                },
                icon: const Icon(Icons.refresh),
                label: const Text('ลองใหม่'),
              ),
            ],
          ),
        ),
      );
    }

    final catalog = catalogAsync.requireValue;
    final allRecipes = recipesAsync.requireValue;
    final profile = profileAsync.requireValue;
    final matchedResults = matchesAsync.requireValue;

    final readyToCookList = matchedResults
        .where((r) => r.tier == MatchTier.readyToCook)
        .toList();
    final missingOneList = matchedResults
        .where((r) => r.tier == MatchTier.missingOne)
        .toList();

    final availableLeftoverTags = allRecipes
        .expand((r) => r.leftoverTags)
        .toSet()
        .toList()
      ..sort();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'MidnightChef',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            TextButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MyKitchenScreen()),
                );
              },
              icon: const Icon(Icons.kitchen, color: Color(0xFFF97316)),
              label: Text(
                'My Kitchen (${profile.equipmentIds.length})',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
          bottom: TabBar(
            indicatorColor: const Color(0xFFF97316),
            tabs: [
              Tab(
                icon: const Icon(Icons.check_circle_outline, size: 18),
                text: 'ทำได้เลย (${readyToCookList.length})',
              ),
              Tab(
                icon: const Icon(Icons.add_shopping_cart, size: 18),
                text: 'ขาด 1 อย่าง (${missingOneList.length})',
              ),
            ],
          ),
        ),
        body: Column(
          children: [
            // Kitchen Context & Filter Strip
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              color: const Color(0xFF27272A),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'วัตถุดิบที่ยืนยันแล้ว (${confirmedIngredients.length} อย่าง)',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                        backgroundColor: const Color(0xFFF97316),
                        label: const Text(
                          'Snap & Detect',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => IngredientConfirmScreen(
                                catalog: catalog,
                                snapDetectService:
                                    ref.read(snapDetectServiceProvider),
                                initialConfirmedIngredients:
                                    confirmedIngredients,
                                onApply: (updated) {
                                  ref
                                      .read(kitchenProfileProvider.notifier)
                                      .updateProfile(
                                        profile.copyWith(ingredients: updated),
                                      );
                                },
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 6),
                      ActionChip(
                        avatar: const Icon(Icons.edit, size: 16, color: Colors.white),
                        backgroundColor: const Color(0xFF10B981),
                        label: const Text(
                          'เลือกวัตถุดิบเอง',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const ManualIngredientInputScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  if (confirmedIngredients.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: confirmedIngredients
                          .map(
                            (ing) => Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                '${ing.nameTh} (${ing.portion.labelTh})',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          avatar: const Icon(Icons.soup_kitchen_outlined, size: 16),
                          selected: onePanOnly,
                          selectedColor: const Color(0xFF065F46),
                          label: const Text('กระทะเดียว'),
                          onSelected: (val) => ref
                              .read(filterOnePanOnlyProvider.notifier)
                              .state = val,
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          avatar: const Icon(Icons.timer_outlined, size: 16),
                          selected: maxDuration == 10,
                          selectedColor: const Color(0xFF1D4ED8),
                          label: const Text('ไม่เกิน 10 นาที'),
                          onSelected: (val) => ref
                              .read(filterMaxDurationMinutesProvider.notifier)
                              .state = val ? 10 : null,
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          avatar: const Icon(Icons.person_outline, size: 16),
                          selected: soloOnly,
                          selectedColor: const Color(0xFF065F46),
                          label: const Text('Solo Survival'),
                          onSelected: (val) => ref
                              .read(filterSoloSurvivalOnlyProvider.notifier)
                              .state = val,
                        ),
                        ...availableLeftoverTags.map((tag) {
                          final isSelected = selectedLeftoverTag == tag;
                          return Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: FilterChip(
                              avatar: const Icon(Icons.recycling, size: 16),
                              selected: isSelected,
                              selectedColor: const Color(0xFFD97706),
                              label: Text(tag),
                              onSelected: (val) => ref
                                  .read(filterLeftoverTagProvider.notifier)
                                  .state = val ? tag : null,
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: TabBarView(
                children: [
                  _RecipeMatchListView(
                    matches: readyToCookList,
                    isReadyTab: true,
                    catalog: catalog,
                    allRecipes: allRecipes,
                    confirmedIngredients: confirmedIngredients,
                  ),
                  _RecipeMatchListView(
                    matches: missingOneList,
                    isReadyTab: false,
                    catalog: catalog,
                    allRecipes: allRecipes,
                    confirmedIngredients: confirmedIngredients,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecipeMatchListView extends StatelessWidget {
  final List<RecipeMatch> matches;
  final bool isReadyTab;
  final IngredientsCatalog catalog;
  final List<Recipe> allRecipes;
  final List<KitchenIngredient> confirmedIngredients;

  const _RecipeMatchListView({
    required this.matches,
    required this.isReadyTab,
    required this.catalog,
    required this.allRecipes,
    required this.confirmedIngredients,
  });

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_meals_outlined, size: 42, color: Colors.white38),
              const SizedBox(height: 12),
              Text(
                isReadyTab
                    ? 'ยังไม่มีเมนูที่ทำได้เลยจากวัตถุดิบและข้อจำกัดด้านอาหารปัจจุบัน'
                    : 'ไม่มีเมนูที่ขาดแค่วัตถุดิบหลัก 1 อย่าง',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white60, fontSize: 15),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: matches.length,
      itemBuilder: (context, index) {
        final match = matches[index];
        final recipe = match.recipe;
        final totalMinutes = recipe.prepTimeMinutes + recipe.cookTimeMinutes;

        String? missingName;
        if (match.missingEssentialIds.isNotEmpty) {
          final missingId = match.missingEssentialIds.first;
          missingName = catalog.findFreshById(missingId)?.nameTh ?? missingId;
        }

        return Card(
          color: const Color(0xFF27272A),
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: isReadyTab
                  ? const Color(0xFF10B981).withOpacity(0.45)
                  : const Color(0xFFF59E0B).withOpacity(0.45),
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RecipeDetailScreen(
                    matchResult: match,
                    catalog: catalog,
                    allRecipes: allRecipes,
                    confirmedIngredients: confirmedIngredients,
                  ),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          recipe.nameTh,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 17,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Chip(
                        visualDensity: VisualDensity.compact,
                        avatar: const Icon(
                          Icons.local_fire_department_outlined,
                          size: 16,
                          color: Color(0xFFF97316),
                        ),
                        label: Text(
                          '${recipe.nutritionPerServing.caloriesKcal} kcal',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    recipe.subtitleTh,
                    style: const TextStyle(color: Colors.white70, fontSize: 13.5),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Chip(
                        visualDensity: VisualDensity.compact,
                        avatar: const Icon(Icons.schedule, size: 15),
                        label: Text(
                          '$totalMinutes นาที',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      if (match.isSoloSurvival)
                        const Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: Color(0xFF065F46),
                          avatar: Icon(Icons.person, size: 15),
                          label: Text(
                            'Solo Survival',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      if (recipe.isOnePan)
                        const Chip(
                          visualDensity: VisualDensity.compact,
                          avatar: Icon(Icons.soup_kitchen_outlined, size: 15),
                          label: Text(
                            'กระทะเดียว',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ...recipe.leftoverTags.map(
                        (tag) => Chip(
                          visualDensity: VisualDensity.compact,
                          avatar: const Icon(Icons.recycling, size: 15),
                          label: Text(tag, style: const TextStyle(fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isReadyTab
                          ? const Color(0xFF10B981).withOpacity(0.15)
                          : const Color(0xFFF59E0B).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isReadyTab
                              ? Icons.check_circle
                              : Icons.warning_amber_rounded,
                          size: 18,
                          color: isReadyTab
                              ? const Color(0xFF34D399)
                              : const Color(0xFFFBBF24),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isReadyTab
                                ? (match.usedSubstitutes.isEmpty
                                    ? 'วัตถุดิบหลักครบ พร้อมทำทันที (ตามเงื่อนไขครัวและความปลอดภัย)'
                                    : 'พร้อมทำทันที (ใช้วัตถุดิบทดแทนที่คุณมี)')
                                : 'ขาดวัตถุดิบหลัก 1 อย่าง: $missingName',
                            style: TextStyle(
                              color: isReadyTab
                                  ? const Color(0xFF34D399)
                                  : const Color(0xFFFBBF24),
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

