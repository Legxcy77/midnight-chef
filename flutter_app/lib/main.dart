import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'domain/services/recipe_matching_service.dart';
import 'presentation/providers/app_providers.dart';
import 'presentation/screens/ingredient_confirm_screen.dart';
import 'presentation/screens/manual_ingredient_input_screen.dart';
import 'presentation/screens/my_kitchen_screen.dart';
import 'presentation/screens/recipe_detail_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  runApp(const ProviderScope(child: MidnightChefApp()));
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

class MidnightDashboardScreen extends ConsumerWidget {
  const MidnightDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogAsync = ref.watch(catalogProvider);
    final recipesAsync = ref.watch(allRecipesProvider);
    final profileAsync = ref.watch(kitchenProfileProvider);
    final matchesAsync = ref.watch(matchedRecipesProvider);
    final confirmedIngredients = ref.watch(confirmedIngredientsProvider);
    final onePanOnly = ref.watch(filterOnePanOnlyProvider);

    if (catalogAsync.isLoading ||
        recipesAsync.isLoading ||
        profileAsync.isLoading ||
        matchesAsync.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final catalog = catalogAsync.requireValue;
    final allRecipes = recipesAsync.requireValue;
    final profile = profileAsync.requireValue;
    final matchedResults = matchesAsync.requireValue;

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
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const MyKitchenScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.kitchen, color: Color(0xFFF97316)),
              label: Text(
                'ครัวของฉัน (${profile.equipmentIds.length})',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
          bottom: TabBar(
            indicatorColor: const Color(0xFFF97316),
            tabs: [
              Tab(text: '✅ ทำได้เลย (${ready100List.length})'),
              Tab(text: '⚠️ ขาด 1 อย่าง (${missingOneList.length})'),
            ],
          ),
        ),
        body: Column(
          children: [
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
                          'วัตถุดิบที่ยืนยันแล้ว (${confirmedIngredients.length} อย่าง):',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      FilterChip(
                        selected: onePanOnly,
                        selectedColor: const Color(0xFF065F46),
                        label: const Text('🍳 กระทะเดียวล้างน้อย'),
                        onSelected: (val) =>
                            ref.read(filterOnePanOnlyProvider.notifier).state =
                                val,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ...confirmedIngredients.map(
                        (ing) => Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            '${ing.nameTh} (${ing.portion.labelTh})',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ),
                      ActionChip(
                        backgroundColor: const Color(0xFF10B981),
                        label: const Text(
                          'เลือกวัตถุดิบเอง (Manual)',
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
                      ActionChip(
                        backgroundColor: const Color(0xFFF97316),
                        label: const Text(
                          '📷 Snap & Detect / แก้ไขวัตถุดิบ',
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
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _RecipeMatchListView(
                    list: ready100List,
                    isReadyTab: true,
                    catalog: catalog,
                    allRecipes: allRecipes,
                    confirmedIngredients: confirmedIngredients,
                  ),
                  _RecipeMatchListView(
                    list: missingOneList,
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
  final List<RecipeMatch> list;
  final bool isReadyTab;
  final dynamic catalog;
  final dynamic allRecipes;
  final dynamic confirmedIngredients;

  const _RecipeMatchListView({
    required this.list,
    required this.isReadyTab,
    required this.catalog,
    required this.allRecipes,
    required this.confirmedIngredients,
  });

  @override
  Widget build(BuildContext context) {
    if (list.isEmpty) {
      return Center(
        child: Text(
          isReadyTab
              ? 'ยังไม่มีเมนูที่ตรงเงื่อนไขและข้อจำกัดด้านอาหารของคุณ'
              : 'ไม่มีเมนูที่ขาดแค่วัตถุดิบหลัก 1 อย่าง',
          style: const TextStyle(color: Colors.white60),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final match = list[index];
        final recipe = match.recipe;

        return Card(
          color: const Color(0xFF27272A),
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            contentPadding: const EdgeInsets.all(14),
            title: Text(
              recipe.nameTh,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text(recipe.subtitleTh),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    Chip(
                      label: Text(
                        '🔥 ${recipe.nutritionPerServing.caloriesKcal} kcal',
                      ),
                    ),
                    if (match.isSoloSurvival)
                      const Chip(
                        backgroundColor: Color(0xFF065F46),
                        label: Text('🆘 Solo Survival'),
                      ),
                    if (recipe.isOnePan)
                      const Chip(label: Text('🍳 กระทะเดียว')),
                  ],
                ),
              ],
            ),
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
          ),
        );
      },
    );
  }
}
