import 'package:flutter/material.dart';
import 'data/datasources/local_json_datasource.dart';
import 'domain/models/recipe_models.dart';
import 'domain/services/recipe_matching_service.dart';
import 'presentation/screens/ingredient_confirm_screen.dart';
import 'presentation/screens/my_kitchen_screen.dart';
import 'presentation/screens/recipe_detail_screen.dart';

void main() {
  runApp(const MidnightChefApp());
}

class MidnightChefApp extends StatelessWidget {
  const MidnightChefApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MidnightChef — เชฟยามดึก',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFF18181B),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFF97316),
          brightness: Brightness.dark,
        ),
      ),
      home: const MidnightDashboardScreen(),
    );
  }
}

class MidnightDashboardScreen extends StatefulWidget {
  const MidnightDashboardScreen({super.key});

  @override
  State<MidnightDashboardScreen> createState() =>
      _MidnightDashboardScreenState();
}

class _MidnightDashboardScreenState extends State<MidnightDashboardScreen> {
  final LocalJsonDataSource _dataSource = LocalJsonDataSource();

  IngredientsCatalog? _catalog;
  List<Recipe> _allRecipes = [];
  bool _isLoading = true;

  // ค่าเริ่มต้นของวัตถุดิบสดในตู้เย็น (หมูสับ + ไข่ไก่ + กระเทียม) เพื่อให้เปิดแอปมาเห็นการทำงานทันที
  Set<String> _freshIngredientIds = {
    'ing_minced_pork',
    'ing_egg',
    'ing_garlic',
  };

  Set<String> _pantryIds = {};
  Set<String> _equipmentIds = {'eq_gas_or_induction_stove', 'eq_microwave'};
  bool _filterOnePanOnly = false;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    final catalog = await _dataSource.loadCatalog();
    final recipes = await _dataSource.loadRecipes();

    final defaultPantry = catalog.pantryStaples
        .where((p) => p.defaultChecked)
        .map((p) => p.id)
        .toSet();

    setState(() {
      _catalog = catalog;
      _allRecipes = recipes;
      _pantryIds = defaultPantry;
      _isLoading = false;
    });
  }

  void _openMyKitchen() {
    if (_catalog == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MyKitchenScreen(
          catalog: _catalog!,
          initialPantryIds: _pantryIds,
          initialEquipmentIds: _equipmentIds,
          onSave: (newPantry, newEquipment) {
            setState(() {
              _pantryIds = newPantry;
              _equipmentIds = newEquipment;
            });
          },
        ),
      ),
    );
  }

  void _openScannerAndQuickTap() {
    if (_catalog == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => IngredientConfirmScreen(
          catalog: _catalog!,
          initialConfirmedIds: _freshIngredientIds,
          onApply: (confirmed) {
            setState(() {
              _freshIngredientIds = confirmed;
            });
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _catalog == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final matchedResults = RecipeMatchingService.matchAndRankRecipes(
      allRecipes: _allRecipes,
      userFreshIngredients: _freshIngredientIds,
      userPantryStaples: _pantryIds,
      userEquipment: _equipmentIds,
      filterOnePanOnly: _filterOnePanOnly,
    );

    final ready100List = matchedResults
        .where((r) => r.tier == MatchTier.readyToCook)
        .toList();
    final missingOneList = matchedResults
        .where((r) => r.tier == MatchTier.missingOne)
        .toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            '🍳 MidnightChef',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            TextButton.icon(
              onPressed: _openMyKitchen,
              icon: const Icon(Icons.kitchen, color: Color(0xFFF97316)),
              label: Text(
                'ครัวของฉัน (${_equipmentIds.length} อุปกรณ์)',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
          bottom: TabBar(
            indicatorColor: const Color(0xFFF97316),
            tabs: [
              Tab(
                text: '✅ ทำได้เลย 100% (${ready100List.length})',
              ),
              Tab(
                text: '⚠️ ขาดแค่ 1 อย่าง (${missingOneList.length})',
              ),
            ],
          ),
        ),
        body: Column(
          children: [
            // Hero Banner: Current Fridge Ingredients & Quick Filter
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              color: const Color(0xFF27272A),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'ของสดในตู้เย็นตอนนี้ (${_freshIngredientIds.length} อย่าง):',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      FilterChip(
                        selected: _filterOnePanOnly,
                        selectedColor: const Color(0xFF065F46),
                        label: const Text('🍳 กระทะเดียวล้างน้อย'),
                        onSelected: (val) =>
                            setState(() => _filterOnePanOnly = val),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ..._freshIngredientIds.map((id) {
                        final item = _catalog!.findFreshById(id);
                        return Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: const Color(0xFF18181B),
                          label: Text(
                            '${item?.icon ?? '🥘'} ${item?.nameTh ?? id}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        );
                      }),
                      ActionChip(
                        backgroundColor: const Color(0xFFF97316),
                        label: const Text(
                          '📷 สแกนเพิ่ม / จิ้มเลือกวัตถุดิบ',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onPressed: _openScannerAndQuickTap,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Tab Views: 100% Match vs Missing 1
            Expanded(
              child: TabBarView(
                children: [
                  _buildRecipeMatchList(ready100List, isReadyTab: true),
                  _buildRecipeMatchList(missingOneList, isReadyTab: false),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: const Color(0xFFF97316),
          foregroundColor: Colors.white,
          onPressed: _openScannerAndQuickTap,
          icon: const Icon(Icons.camera_alt),
          label: const Text(
            'สแกนตู้เย็น / เลือกของสด',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _buildRecipeMatchList(
    List<RecipeMatchResult> list, {
    required bool isReadyTab,
  }) {
    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_meals, size: 48, color: Colors.white38),
              const SizedBox(height: 12),
              Text(
                isReadyTab
                    ? 'ยังไม่มีเมนูที่วัตถุดิบครบ 100%\nลองดูแท็บ "ขาดแค่ 1 อย่าง" หรือกดเพิ่มวัตถุดิบในตู้เย็นดูครับ!'
                    : 'ไม่มีเมนูที่ขาดแค่ 1 อย่างในช่วงนี้',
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
      itemCount: list.length,
      itemBuilder: (context, index) {
        final match = list[index];
        final recipe = match.recipe;
        final totalTime = recipe.prepTimeMinutes + recipe.cookTimeMinutes;

        String? missingName;
        if (match.missingEssentialIds.isNotEmpty) {
          final missingId = match.missingEssentialIds.first;
          missingName =
              _catalog?.findFreshById(missingId)?.nameTh ?? missingId;
        }

        return Card(
          color: const Color(0xFF27272A),
          margin: const EdgeInsets.only(bottom: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: isReadyTab
                  ? const Color(0xFF10B981).withOpacity(0.5)
                  : const Color(0xFFF59E0B).withOpacity(0.5),
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RecipeDetailScreen(
                    matchResult: match,
                    catalog: _catalog!,
                    allRecipes: _allRecipes,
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
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF97316).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '🔥 ${recipe.nutritionPerServing.caloriesKcal} kcal',
                          style: const TextStyle(
                            color: Color(0xFFF97316),
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    recipe.subtitleTh,
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _SmallBadge(
                        text: '⏱️ $totalTime นาที',
                        color: Colors.white12,
                      ),
                      _SmallBadge(
                        text: '💪 โปรตีน ${recipe.nutritionPerServing.proteinG}g',
                        color: Colors.white12,
                      ),
                      if (recipe.isOnePan)
                        const _SmallBadge(
                          text: '🍳 กระทะเดียว',
                          color: Color(0xFF065F46),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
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
                    child: Text(
                      isReadyTab
                          ? (match.usedSubstitutes.isEmpty
                              ? '✅ วัตถุดิบในตู้เย็นครบ 100% เริ่มทำได้เลย!'
                              : '🔄 ทำได้เลย! (ใช้วัตถุดิบทดแทนที่คุณมีในตู้เย็น)')
                          : '⚠️ ขาดอีกแค่ 1 อย่าง: "$missingName"',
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
          ),
        );
      },
    );
  }
}

class _SmallBadge extends StatelessWidget {
  final String text;
  final Color color;

  const _SmallBadge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, color: Colors.white),
      ),
    );
  }
}
