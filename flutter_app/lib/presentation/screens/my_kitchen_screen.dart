import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/kitchen_scaler.dart';
import '../../domain/models/recipe_models.dart';
import '../providers/app_providers.dart';

class MyKitchenScreen extends ConsumerStatefulWidget {
  const MyKitchenScreen({super.key});

  @override
  ConsumerState<MyKitchenScreen> createState() => _MyKitchenScreenState();
}

class _MyKitchenScreenState extends ConsumerState<MyKitchenScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(catalogProvider);
    final profileAsync = ref.watch(kitchenProfileProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Kitchen'),
        leading: const Icon(Icons.kitchen),
      ),
      body: catalogAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => _ErrorStateView(
          message: 'ไม่สามารถโหลดข้อมูลวัตถุดิบได้: $err',
          onRetry: () => ref.invalidate(catalogProvider),
        ),
        data: (catalog) {
          return profileAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => _ErrorStateView(
              message: 'ไม่สามารถโหลดข้อมูลครัวของคุณได้: $err',
              onRetry: () => ref.invalidate(kitchenProfileProvider),
            ),
            data: (profile) => _buildContent(context, catalog, profile),
          );
        },
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    IngredientsCatalog catalog,
    UserKitchenProfile profile,
  ) {
    final notifier = ref.read(kitchenProfileProvider.notifier);
    final addedIds = profile.ingredients.map((i) => i.canonicalId).toSet();

    final query = _searchQuery.trim().toLowerCase();
    final filteredCatalog = catalog.freshIngredients.where((item) {
      if (query.isEmpty) return true;
      return item.nameTh.toLowerCase().contains(query) ||
          item.yoloLabel.toLowerCase().contains(query) ||
          item.aliases.any((a) => a.toLowerCase().contains(query));
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. Safety Disclaimer Banner (No allergy guarantee)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFEF4444).withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFEF4444).withOpacity(0.4)),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.warning_amber_rounded, color: Color(0xFFFCA5A5), size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  UserKitchenProfile.kSafetyDisclaimerTh,
                  style: TextStyle(color: Color(0xFFFCA5A5), fontSize: 12.5),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // 2. Current Kitchen Ingredients + Search/Add
        const Text(
          'วัตถุดิบในครัวของคุณ',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _searchController,
          decoration: InputDecoration(
            hintText: 'ค้นหาและเพิ่มวัตถุดิบ (เช่น หมูสับ, หมูบด, ไข่)',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    tooltip: 'ล้างคำค้นหา',
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
            filled: true,
            fillColor: const Color(0xFF27272A),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
          onChanged: (val) => setState(() => _searchQuery = val),
        ),
        const SizedBox(height: 12),

        // Quick-add results from Canonical Catalog
        if (filteredCatalog.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'ไม่พบวัตถุดิบที่ตรงกับคำค้นหาในรายการมาตรฐาน',
              style: TextStyle(color: Colors.white54),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: filteredCatalog.map((item) {
              final alreadyAdded = addedIds.contains(item.id);
              return ActionChip(
                avatar: Icon(
                  alreadyAdded ? Icons.check : Icons.add,
                  size: 18,
                  color: alreadyAdded ? const Color(0xFF10B981) : Colors.white,
                ),
                backgroundColor: alreadyAdded
                    ? const Color(0xFF10B981).withOpacity(0.18)
                    : const Color(0xFF27272A),
                label: Text(item.nameTh),
                onPressed: alreadyAdded
                    ? null
                    : () => notifier.addIngredient(item),
              );
            }).toList(),
          ),
        const SizedBox(height: 16),

        // Current confirmed ingredients list
        if (profile.ingredients.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF27272A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Column(
              children: [
                Icon(Icons.restaurant_outlined, size: 36, color: Colors.white38),
                SizedBox(height: 8),
                Text(
                  'ยังไม่มีวัตถุดิบในครัวของคุณ',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 4),
                Text(
                  'เลือกวัตถุดิบจากรายการด้านบนเพื่อกำหนดปริมาณและสถานะการเตรียม',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white60, fontSize: 13),
                ),
              ],
            ),
          )
        else
          ...profile.ingredients.map((ing) {
            final catalogItem = catalog.findFreshById(ing.canonicalId);
            final supportedStates = catalogItem?.supportedPrepStates ??
                const [PreparationState.raw];

            return Card(
              color: const Color(0xFF27272A),
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.restaurant, size: 18, color: Color(0xFFF97316)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ing.nameTh,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'ลบวัตถุดิบ ${ing.nameTh}',
                          icon: const Icon(Icons.delete_outline, color: Colors.white70),
                          onPressed: () =>
                              notifier.removeIngredient(ing.canonicalId),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'ปริมาณโดยประมาณ:',
                      style: TextStyle(fontSize: 12, color: Colors.white60),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      children: RoughPortion.values.map((p) {
                        return ChoiceChip(
                          selected: ing.portion == p,
                          label: Text(p.labelTh),
                          onSelected: (_) => notifier.updateIngredientPortion(
                            ing.canonicalId,
                            p,
                          ),
                        );
                      }).toList(),
                    ),
                    if (supportedStates.length > 1) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'สถานะวัตถุดิบ:',
                        style: TextStyle(fontSize: 12, color: Colors.white60),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        children: supportedStates.map((prepState) {
                          return ChoiceChip(
                            selected: ing.preparationState == prepState,
                            label: Text(prepState.labelTh),
                            onSelected: (_) =>
                                notifier.updateIngredientPrepState(
                              ing.canonicalId,
                              prepState,
                              catalog,
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),

        const SizedBox(height: 24),

        // 3. Dietary Restrictions
        const Text(
          'ข้อจำกัดด้านอาหาร & การแพ้',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: catalog.dietaryBlacklistCatalog.map((item) {
            final isRestricted = profile.dietaryRestrictions.contains(item.id);
            return FilterChip(
              avatar: const Icon(Icons.block, size: 16),
              selected: isRestricted,
              selectedColor: const Color(0xFFEF4444).withOpacity(0.28),
              checkmarkColor: const Color(0xFFFCA5A5),
              label: Text(item.nameTh),
              onSelected: (_) => notifier.toggleDietaryRestriction(item.id),
            );
          }).toList(),
        ),
        const SizedBox(height: 24),

        // 4. Equipment Management
        const Text(
          'อุปกรณ์ทำครัวที่มี',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ...catalog.equipmentCatalog.map((eq) {
          final isChecked = profile.equipmentIds.contains(eq.id);
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            color: isChecked ? const Color(0xFF27272A) : const Color(0xFF1F1F22),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: isChecked ? const Color(0xFFF97316) : Colors.white12,
                width: isChecked ? 2 : 1,
              ),
            ),
            child: CheckboxListTile(
              value: isChecked,
              activeColor: const Color(0xFFF97316),
              secondary: const Icon(Icons.kitchen_outlined),
              title: Text(
                eq.nameTh,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'รองรับ: ${eq.capabilities.join(', ')}',
                style: const TextStyle(fontSize: 12, color: Colors.white54),
              ),
              onChanged: (_) => notifier.toggleEquipment(eq.id),
            ),
          );
        }),
        const SizedBox(height: 24),

        // 5. Pantry Staples
        const Text(
          'เครื่องปรุง & ของติดบ้าน',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: catalog.pantryStaples.map((pantry) {
            final isSelected = profile.pantryIds.contains(pantry.id);
            return FilterChip(
              selected: isSelected,
              selectedColor: const Color(0xFF10B981).withOpacity(0.25),
              checkmarkColor: const Color(0xFF10B981),
              label: Text(pantry.nameTh),
              onSelected: (_) => notifier.togglePantry(pantry.id),
            );
          }).toList(),
        ),
        const SizedBox(height: 32),
      ],
    );
  }
}

class _ErrorStateView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorStateView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 42, color: Color(0xFFEF4444)),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('ลองใหม่'),
            ),
          ],
        ),
      ),
    );
  }
}
