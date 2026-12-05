import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/kitchen_scaler.dart';
import '../../domain/models/recipe_models.dart';
import '../providers/app_providers.dart';

/// Offline manual ingredient selection screen matching Figma `03 Manual Input (1:4)`.
class ManualIngredientInputScreen extends ConsumerStatefulWidget {
  const ManualIngredientInputScreen({super.key});

  @override
  ConsumerState<ManualIngredientInputScreen> createState() =>
      _ManualIngredientInputScreenState();
}

class _ManualIngredientInputScreenState
    extends ConsumerState<ManualIngredientInputScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String _selectedCategory = 'all';
  final Map<String, KitchenIngredient> _stagedByCanonicalId = {};
  bool _initializedFromProfile = false;
  bool _isSaving = false;
  String? _saveErrorMessage;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _initFromProfileIfNeeded(UserKitchenProfile profile) {
    if (_initializedFromProfile) return;
    _initializedFromProfile = true;
    for (final existing in profile.ingredients) {
      _stagedByCanonicalId[existing.canonicalId] = existing;
    }
  }

  void _selectCatalogItem(FreshIngredientCatalogItem item) {
    if (_stagedByCanonicalId.containsKey(item.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('มี "${item.nameTh}" อยู่ในรายการที่เลือกแล้ว'),
          duration: const Duration(seconds: 1),
        ),
      );
      return;
    }

    final defaultPrep = item.supportedPrepStates.isNotEmpty
        ? item.supportedPrepStates.first
        : PreparationState.raw;

    setState(() {
      _stagedByCanonicalId[item.id] = KitchenIngredient(
        canonicalId: item.id,
        nameTh: item.nameTh,
        userConfirmed: true,
        preparationState: defaultPrep,
        portion: RoughPortion.normal,
        allergens: item.allergens,
        allergenVerified: item.allergenVerified,
        source: IngredientSource.manualSearch,
      );
    });
  }

  Future<void> _confirmAndSave(IngredientsCatalog catalog) async {
    if (_isSaving) return;
    setState(() {
      _isSaving = true;
      _saveErrorMessage = null;
    });

    try {
      await ref
          .read(kitchenProfileProvider.notifier)
          .replaceConfirmedIngredients(
            _stagedByCanonicalId.values.toList(),
            catalog,
          );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _saveErrorMessage = 'บันทึกข้อมูลไม่สำเร็จ กรุณาลองใหม่อีกครั้ง';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(catalogProvider);
    final profileAsync = ref.watch(kitchenProfileProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('เลือกวัตถุดิบเอง', style: AppTypography.titleMedium),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, size: 28),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'เลือกแล้ว ${_stagedByCanonicalId.length}',
                  style: AppTypography.labelBold.copyWith(fontSize: 11),
                ),
              ),
            ),
          ),
        ],
      ),
      body: catalogAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Text('ไม่สามารถโหลดรายการวัตถุดิบได้: $err'),
        ),
        data: (catalog) {
          return profileAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(
              child: Text('ไม่สามารถโหลดข้อมูลครัวได้: $err'),
            ),
            data: (profile) {
              _initFromProfileIfNeeded(profile);
              return _buildBody(context, catalog);
            },
          );
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context, IngredientsCatalog catalog) {
    final searchResults = catalog.searchFreshIngredients(_query).where((item) {
      if (_selectedCategory == 'all') return true;
      if (_selectedCategory == 'meat_egg') {
        return item.category == 'meat' || item.category == 'egg_dairy';
      }
      if (_selectedCategory == 'vegetable') {
        return item.category == 'vegetable';
      }
      return item.category != 'meat' &&
          item.category != 'egg_dairy' &&
          item.category != 'vegetable';
    }).toList();

    final stagedList = _stagedByCanonicalId.values.toList();

    final categories = const [
      ('all', 'ทั้งหมด'),
      ('meat_egg', 'เนื้อสัตว์ & ไข่'),
      ('vegetable', 'ผัก'),
      ('aromatics', 'เครื่องเทศ'),
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
          child: TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'ค้นหาวัตถุดิบในตู้เย็น (เช่น หมูบด, ไข่, คะน้า)...',
              hintStyle: AppTypography.bodySmall,
              prefixIcon: const Icon(Icons.search, color: AppColors.inkSecondary),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      tooltip: 'ล้างคำค้นหา',
                      icon: const Icon(Icons.clear, color: AppColors.inkSecondary),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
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

        // Category pills
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, index) {
              final (key, label) = categories[index];
              final active = _selectedCategory == key;
              return InkWell(
                onTap: () => setState(() => _selectedCategory = key),
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: active ? AppColors.inkPrimary : AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? Colors.white : AppColors.inkSecondary,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            children: [
              if (searchResults.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.search_off, size: 32, color: AppColors.inkMuted),
                      SizedBox(height: 8),
                      Text(
                        'ไม่พบวัตถุดิบที่ตรงกับคำค้นหา\nลองใช้ชื่อเรียกอื่นหรือล้างคำค้นหา',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall,
                      ),
                    ],
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: searchResults.map((item) {
                    final selected = _stagedByCanonicalId.containsKey(item.id);
                    return ActionChip(
                      backgroundColor: selected
                          ? AppColors.inkPrimary
                          : AppColors.surfaceSubtle,
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      avatar: Icon(
                        selected ? Icons.check_rounded : Icons.add_rounded,
                        size: 16,
                        color: selected ? Colors.white : AppColors.inkPrimary,
                      ),
                      label: Text(
                        item.nameTh,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: selected ? Colors.white : AppColors.inkPrimary,
                        ),
                      ),
                      onPressed: () => _selectCatalogItem(item),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 20),
              Text(
                'วัตถุดิบที่เลือกไว้ (${stagedList.length})',
                style: AppTypography.titleMedium,
              ),
              const SizedBox(height: 10),
              if (stagedList.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Text(
                    'ยังไม่ได้เลือกวัตถุดิบ — แตะที่รายการด้านบนเพื่อเพิ่มเข้าคลังครัว',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodySmall,
                  ),
                )
              else
                ...stagedList.map((ing) {
                  final catalogItem = catalog.findFreshById(ing.canonicalId);
                  final supportedStates = catalogItem?.supportedPrepStates ??
                      const [PreparationState.raw];

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(ing.nameTh,
                                  style: AppTypography.titleMedium),
                            ),
                            IconButton(
                              tooltip: 'ลบ ${ing.nameTh}',
                              icon: const Icon(Icons.close,
                                  size: 18, color: AppColors.inkSecondary),
                              onPressed: () {
                                setState(() {
                                  _stagedByCanonicalId.remove(ing.canonicalId);
                                });
                              },
                            ),
                          ],
                        ),
                        const Text('ปริมาณ:', style: AppTypography.bodySmall),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          children: RoughPortion.values.map((p) {
                            return ChoiceChip(
                              selected: ing.portion == p,
                              label: Text(p.labelTh),
                              onSelected: (_) {
                                setState(() {
                                  _stagedByCanonicalId[ing.canonicalId] =
                                      ing.copyWith(portion: p);
                                });
                              },
                            );
                          }).toList(),
                        ),
                        if (supportedStates.length > 1) ...[
                          const SizedBox(height: 8),
                          const Text('สถานะ:', style: AppTypography.bodySmall),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            children: supportedStates.map((s) {
                              return ChoiceChip(
                                selected: ing.preparationState == s,
                                label: Text(s.labelTh),
                                onSelected: (_) {
                                  setState(() {
                                    _stagedByCanonicalId[ing.canonicalId] =
                                        ing.copyWith(preparationState: s);
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),

        if (_saveErrorMessage != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              _saveErrorMessage!,
              style: const TextStyle(color: AppColors.alertCoral, fontSize: 13),
            ),
          ),

        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          decoration: const BoxDecoration(
            color: AppColors.background,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: FilledButton(
            onPressed: _isSaving ? null : () => _confirmAndSave(catalog),
            child: Text(
              _isSaving
                  ? 'กำลังบันทึก...'
                  : (_saveErrorMessage != null
                      ? 'ลองบันทึกอีกครั้ง (${stagedList.length} รายการ)'
                      : 'ยืนยันวัตถุดิบ (${stagedList.length} รายการ)'),
            ),
          ),
        ),
      ],
    );
  }
}
