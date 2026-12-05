import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../domain/models/recipe_models.dart';
import '../../domain/services/recipe_matching_service.dart';
import '../providers/app_providers.dart';
import 'ingredient_confirm_screen.dart';
import 'manual_ingredient_input_screen.dart';
import 'my_kitchen_screen.dart';
import 'recipe_detail_screen.dart';

/// Home & Recipe Discovery screen matching Figma `01 Discovery (1:2)`.
class RecipeDiscoveryScreen extends ConsumerStatefulWidget {
  const RecipeDiscoveryScreen({super.key});

  @override
  ConsumerState<RecipeDiscoveryScreen> createState() =>
      _RecipeDiscoveryScreenState();
}

class _RecipeDiscoveryScreenState extends ConsumerState<RecipeDiscoveryScreen> {
  int _selectedTier = 0; // 0 = ทำได้เลย, 1 = ขาด 1 อย่าง
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openSnapDetect(
    BuildContext context,
    IngredientsCatalog catalog,
    UserKitchenProfile profile,
    List<KitchenIngredient> confirmedIngredients,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => IngredientConfirmScreen(
          catalog: catalog,
          snapDetectService: ref.read(snapDetectServiceProvider),
          initialConfirmedIngredients: confirmedIngredients,
          onApply: (updated) {
            ref.read(kitchenProfileProvider.notifier).updateProfile(
                  profile.copyWith(ingredients: updated),
                );
          },
        ),
      ),
    );
  }

  void _openManualInput(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ManualIngredientInputScreen(),
      ),
    );
  }

  void _openMyKitchen(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const MyKitchenScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(catalogProvider);
    final recipesAsync = ref.watch(allRecipesProvider);
    final profileAsync = ref.watch(kitchenProfileProvider);
    final matchesAsync = ref.watch(matchedRecipesProvider);
    final confirmedIngredients = ref.watch(confirmedIngredientsProvider);

    final onePanOnly = ref.watch(filterOnePanOnlyProvider);
    final soloOnly = ref.watch(filterSoloSurvivalOnlyProvider);
    final maxDuration = ref.watch(filterMaxDurationMinutesProvider);

    if (catalogAsync.isLoading ||
        recipesAsync.isLoading ||
        profileAsync.isLoading ||
        matchesAsync.isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (catalogAsync.hasError ||
        recipesAsync.hasError ||
        profileAsync.hasError ||
        matchesAsync.hasError) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('MidnightChef')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  size: 40, color: AppColors.alertCoral),
              const SizedBox(height: 12),
              const Text('ไม่สามารถโหลดข้อมูลสูตรอาหารได้'),
              const SizedBox(height: 12),
              FilledButton.icon(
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

    final query = _searchQuery.trim().toLowerCase();
    bool matchesSearch(RecipeMatch m) {
      if (query.isEmpty) return true;
      return m.recipe.nameTh.toLowerCase().contains(query) ||
          m.recipe.subtitleTh.toLowerCase().contains(query) ||
          m.recipe.tags.any((t) => t.toLowerCase().contains(query));
    }

    final readyToCookList = matchedResults
        .where((r) => r.tier == MatchTier.readyToCook && matchesSearch(r))
        .toList();
    final missingOneList = matchedResults
        .where((r) => r.tier == MatchTier.missingOne && matchesSearch(r))
        .toList();

    final visibleRecipes = _selectedTier == 0 ? readyToCookList : missingOneList;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            // 1. Clean Top Header (MidnightChef / ดึกนี้ทำอะไรกินดี)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                child: Row(
                  children: [
                    _CircleIconButton(
                      icon: Icons.menu_rounded,
                      tooltip: 'เลือกวัตถุดิบเอง',
                      onTap: () => _openManualInput(context),
                    ),
                    const Expanded(
                      child: Column(
                        children: [
                          Text('MidnightChef', style: AppTypography.titleMedium),
                          SizedBox(height: 2),
                          Text('ดึกนี้ทำอะไรกินดี', style: AppTypography.bodySmall),
                        ],
                      ),
                    ),
                    _CircleIconButton(
                      icon: Icons.soup_kitchen_outlined,
                      tooltip: 'ครัวของฉัน',
                      onTap: () => _openMyKitchen(context),
                    ),
                  ],
                ),
              ),
            ),

            // 2. Dark Hero Banner (Snap & Detect CTA)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.inkPrimary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'สแกนของในตู้เย็น',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'AI ออฟไลน์ · 12 วัตถุดิบไทย (${confirmedIngredients.length} ที่ยืนยันแล้ว)',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFFB8B8BF),
                              ),
                            ),
                            const SizedBox(height: 14),
                            InkWell(
                              onTap: () => _openSnapDetect(
                                context,
                                catalog,
                                profile,
                                confirmedIngredients,
                              ),
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.camera_alt_outlined,
                                      size: 16,
                                      color: AppColors.inkPrimary,
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'เปิดกล้องสแกน',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.inkPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 82,
                        height: 82,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: const Icon(
                          Icons.restaurant_outlined,
                          size: 38,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // 3. Search Bar + Manual Input Button
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        decoration: InputDecoration(
                          hintText: 'ค้นหาเมนู หรือวัตถุดิบ...',
                          hintStyle: AppTypography.bodySmall,
                          prefixIcon: const Icon(
                            Icons.search,
                            size: 20,
                            color: AppColors.inkSecondary,
                          ),
                          filled: true,
                          fillColor: AppColors.surfaceSubtle,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    InkWell(
                      onTap: () => _openManualInput(context),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.tune_rounded,
                          size: 20,
                          color: AppColors.inkPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 4. 5 Monochrome Circular Quick Filters (no emojis)
            SliverToBoxAdapter(
              child: SizedBox(
                height: 84,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    _CircularFilterItem(
                      icon: Icons.check_rounded,
                      label: 'ทำได้เลย (${readyToCookList.length})',
                      selected: _selectedTier == 0,
                      onTap: () => setState(() => _selectedTier = 0),
                    ),
                    const SizedBox(width: 14),
                    _CircularFilterItem(
                      icon: Icons.add_rounded,
                      label: 'ขาด 1 อย่าง (${missingOneList.length})',
                      selected: _selectedTier == 1,
                      onTap: () => setState(() => _selectedTier = 1),
                    ),
                    const SizedBox(width: 14),
                    _CircularFilterItem(
                      icon: Icons.outdoor_grill_outlined,
                      label: 'กระทะเดียว',
                      selected: onePanOnly,
                      onTap: () => ref
                          .read(filterOnePanOnlyProvider.notifier)
                          .state = !onePanOnly,
                    ),
                    const SizedBox(width: 14),
                    _CircularFilterItem(
                      icon: Icons.timer_outlined,
                      label: '≤10 นาที',
                      selected: maxDuration == 10,
                      onTap: () => ref
                          .read(filterMaxDurationMinutesProvider.notifier)
                          .state = (maxDuration == 10 ? null : 10),
                    ),
                    const SizedBox(width: 14),
                    _CircularFilterItem(
                      icon: Icons.nightlight_outlined,
                      label: 'Solo',
                      selected: soloOnly,
                      onTap: () => ref
                          .read(filterSoloSurvivalOnlyProvider.notifier)
                          .state = !soloOnly,
                    ),
                  ],
                ),
              ),
            ),

            // 5. Recipe Cards Grid (2-column full-bleed photo-style cards)
            if (visibleRecipes.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.restaurant_menu_outlined,
                        size: 44,
                        color: AppColors.inkMuted,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _selectedTier == 0
                            ? 'ยังไม่มีเมนูที่ทำได้ทันทีจากของตอนนี้'
                            : 'ยังไม่มีเมนูที่ขาดแค่วัตถุดิบหลัก 1 อย่าง',
                        textAlign: TextAlign.center,
                        style: AppTypography.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'ลองแตะสแกนตู้เย็นหรือเลือกวัตถุดิบเพิ่มดูนะ',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall,
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 0.64,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final match = visibleRecipes[index];
                      return _DiscoveryRecipeCard(
                        match: match,
                        catalog: catalog,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => RecipeDetailScreen(
                                matchResult: match,
                                catalog: catalog,
                                allRecipes: allRecipes,
                                confirmedIngredients: confirmedIngredients,
                              ),
                            ),
                          );
                        },
                      );
                    },
                    childCount: visibleRecipes.length,
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.background,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          backgroundColor: AppColors.background,
          elevation: 0,
          selectedItemColor: AppColors.inkPrimary,
          unselectedItemColor: AppColors.inkSecondary,
          selectedFontSize: 11,
          unselectedFontSize: 11,
          currentIndex: 0,
          onTap: (index) {
            if (index == 1) {
              _openManualInput(context);
            } else if (index == 2) {
              _openSnapDetect(context, catalog, profile, confirmedIngredients);
            } else if (index == 3) {
              _openMyKitchen(context);
            }
          },
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: 'หน้าแรก',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.grid_view_outlined),
              label: 'เลือกเอง',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.camera_alt_outlined),
              label: 'สแกน',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.soup_kitchen_outlined),
              label: 'ครัวฉัน',
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: Container(
          width: 38,
          height: 38,
          decoration: const BoxDecoration(
            color: AppColors.surfaceSubtle,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 19, color: AppColors.inkPrimary),
        ),
      ),
    );
  }
}

class _CircularFilterItem extends StatelessWidget {
  const _CircularFilterItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: selected ? AppColors.inkPrimary : AppColors.surfaceSubtle,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 20,
              color: selected ? Colors.white : AppColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppColors.inkPrimary : AppColors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscoveryRecipeCard extends StatelessWidget {
  const _DiscoveryRecipeCard({
    required this.match,
    required this.catalog,
    required this.onTap,
  });

  final RecipeMatch match;
  final IngredientsCatalog catalog;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final recipe = match.recipe;
    final isReady = match.tier == MatchTier.readyToCook;
    final missingNames = match.missingEssentialIds
        .map((id) => catalog.findFreshById(id)?.nameTh ?? id)
        .join(', ');

    final statusText =
        isReady ? 'ทำได้เลย' : 'ขาด: $missingNames';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF3A3531),
              Color(0xFF1E1B18),
            ],
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Subtle centered monochrome culinary emblem until per-dish photos are bundled
            Positioned(
              top: 46,
              left: 0,
              right: 0,
              child: Icon(
                recipe.isOnePan
                    ? Icons.local_fire_department_outlined
                    : Icons.soup_kitchen_outlined,
                size: 56,
                color: Colors.white.withValues(alpha: 0.16),
              ),
            ),
            // Dark bottom scrim
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 150,
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x00000000),
                      Color(0xD8000000),
                    ],
                  ),
                ),
              ),
            ),
            // Top-left status badge
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      statusText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: isReady
                            ? AppColors.readyGreen
                            : AppColors.heatAmber,
                      ),
                    ),
                  ),
                  if (match.isSoloSurvival)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Solo Survival',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Bottom title & metadata
            Positioned(
              left: 12,
              right: 12,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    recipe.nameTh,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${recipe.prepTimeMinutes + recipe.cookTimeMinutes} นาที · ${recipe.isOnePan ? '1 กระทะ' : '${recipe.nutritionPerServing.caloriesKcal} kcal'}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFFD4D4D8),
                    ),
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
