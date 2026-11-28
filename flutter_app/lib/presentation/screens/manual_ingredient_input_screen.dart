import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/kitchen_scaler.dart';
import '../../domain/models/recipe_models.dart';
import '../providers/app_providers.dart';

/// Offline manual ingredient selection screen independent of camera/ML.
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
      appBar: AppBar(
        title: const Text('เลือกวัตถุดิบเอง (Manual Input)'),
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
    final results = catalog.searchFreshIngredients(_query);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'ค้นหาชื่อไทย, ชื่ออังกฤษ, หรือคำเรียกอื่น (เช่น หมูบด)',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      tooltip: 'ล้างคำค้นหา',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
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
            onChanged: (val) => setState(() => _query = val),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                _query.trim().isEmpty
                    ? 'รายการวัตถุดิบมาตรฐานทั้งหมด (${results.length})'
                    : 'ผลการค้นหา (${results.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 10),
              if (results.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF27272A),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.search_off, color: Colors.white54),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'ไม่พบวัตถุดิบที่ตรงกับคำค้นหา ลองใช้คำอื่นหรือล้างคำค้นหา',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: results.map((item) {
                    final selected = _stagedByCanonicalId.containsKey(item.id);
                    return ActionChip(
                      avatar: Icon(
                        selected ? Icons.check_circle : Icons.add_circle_outline,
                        size: 18,
                        color: selected ? const Color(0xFF10B981) : Colors.white,
                      ),
                      backgroundColor: selected
                          ? const Color(0xFF10B981).withOpacity(0.2)
                          : const Color(0xFF27272A),
                      label: Text(item.nameTh),
                      onPressed: () => _selectCatalogItem(item),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 24),
              Text(
                'วัตถุดิบที่เลือกไว้ (${_stagedByCanonicalId.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 10),
              if (_stagedByCanonicalId.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF27272A),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.playlist_add, size: 32, color: Colors.white38),
                      SizedBox(height: 8),
                      Text(
                        'ยังไม่ได้เลือกวัตถุดิบ',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'แตะที่วัตถุดิบด้านบนเพื่อเพิ่มและกำหนดปริมาณ',
                        style: TextStyle(color: Colors.white60, fontSize: 13),
                      ),
                    ],
                  ),
                )
              else
                ..._stagedByCanonicalId.values.map((ing) {
                  final catItem = catalog.findFreshById(ing.canonicalId);
                  final supportedStates = catItem?.supportedPrepStates ??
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
                              const Icon(
                                Icons.restaurant,
                                size: 18,
                                color: Color(0xFFF97316),
                              ),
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
                                tooltip: 'นำ ${ing.nameTh} ออก',
                                icon: const Icon(Icons.close, size: 20),
                                onPressed: () => setState(() {
                                  _stagedByCanonicalId.remove(ing.canonicalId);
                                }),
                              ),
                            ],
                          ),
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
                            Wrap(
                              spacing: 8,
                              children: supportedStates.map((prep) {
                                return ChoiceChip(
                                  selected: ing.preparationState == prep,
                                  label: Text(prep.labelTh),
                                  onSelected: (_) {
                                    setState(() {
                                      _stagedByCanonicalId[ing.canonicalId] =
                                          ing.copyWith(preparationState: prep);
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_saveErrorMessage != null) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFEF4444)),
                    ),
                    child: Text(
                      _saveErrorMessage!,
                      style: const TextStyle(color: Color(0xFFFCA5A5)),
                    ),
                  ),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _isSaving ? null : () => _confirmAndSave(catalog),
                    icon: const Icon(Icons.check),
                    label: Text(
                      _isSaving
                          ? 'กำลังบันทึก...'
                          : (_saveErrorMessage != null
                              ? 'ลองบันทึกอีกครั้ง (${_stagedByCanonicalId.length} รายการ)'
                              : 'ยืนยันวัตถุดิบ (${_stagedByCanonicalId.length} รายการ)'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

