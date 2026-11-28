import 'package:flutter/material.dart';
import '../../core/utils/kitchen_scaler.dart';
import '../../domain/models/recipe_models.dart';
import '../../domain/services/snap_detect_service.dart';
import '../../domain/services/yolo_evaluation_service.dart';

class IngredientConfirmScreen extends StatefulWidget {
  final IngredientsCatalog catalog;
  final SnapDetectService snapDetectService;
  final List<KitchenIngredient> initialConfirmedIngredients;
  final void Function(List<KitchenIngredient> confirmedIngredients) onApply;

  const IngredientConfirmScreen({
    super.key,
    required this.catalog,
    required this.snapDetectService,
    required this.initialConfirmedIngredients,
    required this.onApply,
  });

  @override
  State<IngredientConfirmScreen> createState() =>
      _IngredientConfirmScreenState();
}

class _IngredientConfirmScreenState extends State<IngredientConfirmScreen> {
  late Map<String, KitchenIngredient> _confirmedMap;
  List<AmbiguousDetection> _ambiguousItems = [];
  bool _torchEnabled = false;
  bool _isScanning = false;
  bool _showManualFallbackHint = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _confirmedMap = {
      for (final item in widget.initialConfirmedIngredients)
        item.canonicalId: item.copyWith(userConfirmed: true),
    };
  }

  Future<void> _runSnapAndDetect() async {
    setState(() {
      _isScanning = true;
      _showManualFallbackHint = false;
    });

    final snapResult = await widget.snapDetectService.captureAndDetect(
      torchEnabled: _torchEnabled,
    );

    if (snapResult.isEmpty) {
      setState(() {
        _isScanning = false;
        _showManualFallbackHint = true;
      });
      return;
    }

    final evalResult = YoloEvaluationService.evaluateDetections(
      rawDetections: snapResult.detections,
      catalog: widget.catalog,
    );

    setState(() {
      _isScanning = false;
      _ambiguousItems = evalResult.ambiguousItems;
      _showManualFallbackHint = evalResult.requiresManualFallback;

      // เพิ่มรายการที่ความมั่นใจสูงเข้าเป็นตัวเลือกให้ผู้ใช้ยืนยัน (Human-in-the-loop)
      for (final det in evalResult.highConfidenceDetections) {
        final item = widget.catalog.findFreshByYoloClassId(det.yoloClassId);
        if (item != null && !_confirmedMap.containsKey(item.id)) {
          _confirmedMap[item.id] = KitchenIngredient(
            canonicalId: item.id,
            nameTh: item.nameTh,
            userConfirmed: true,
            allergens: item.allergens,
            allergenVerified: item.allergenVerified,
            source: IngredientSource.detected,
          );
        }
      }
    });
  }

  void _resolveAmbiguous(AmbiguousDetection item, String? chosenCanonicalId) {
    setState(() {
      _ambiguousItems.remove(item);
      if (chosenCanonicalId != null) {
        final cat = widget.catalog.findFreshById(chosenCanonicalId);
        if (cat != null) {
          _confirmedMap[cat.id] = KitchenIngredient(
            canonicalId: cat.id,
            nameTh: cat.nameTh,
            userConfirmed: true,
            allergens: cat.allergens,
            allergenVerified: cat.allergenVerified,
            source: IngredientSource.detected,
          );
        }
      }
    });
  }

  void _toggleQuickTapIngredient(FreshIngredientCatalogItem item, bool selected) {
    setState(() {
      if (selected) {
        _confirmedMap[item.id] = KitchenIngredient(
          canonicalId: item.id,
          nameTh: item.nameTh,
          userConfirmed: true,
          allergens: item.allergens,
          allergenVerified: item.allergenVerified,
          source: IngredientSource.quickTap,
        );
      } else {
        _confirmedMap.remove(item.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final filteredCatalog = widget.catalog.freshIngredients.where((ing) {
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.trim().toLowerCase();
      return ing.nameTh.toLowerCase().contains(q) ||
          ing.aliases.any((a) => a.toLowerCase().contains(q));
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('📷 Snap & Detect + ยืนยันวัตถุดิบ'),
        actions: [
          IconButton(
            tooltip: 'เปิด/ปิดไฟแฟลช (Torch)',
            icon: Icon(
              _torchEnabled ? Icons.flash_on : Icons.flash_off,
              color: _torchEnabled ? const Color(0xFFFBBF24) : Colors.white70,
            ),
            onPressed: () => setState(() => _torchEnabled = !_torchEnabled),
          ),
          TextButton(
            onPressed: () => setState(() {
              _confirmedMap.clear();
              _ambiguousItems.clear();
            }),
            child: const Text('ล้าง'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF27272A),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFF97316).withOpacity(0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Snap & Detect (ถ่ายภาพนิ่งแล้วปิดกล้องทันที)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  '💡 แฟลช: ${_torchEnabled ? "เปิดอยู่" : "ปิดอยู่"} · กล้องจะปิดทันทีหลังถ่ายเพื่อกันเครื่องร้อน (ผล AI เป็นเพียงคำแนะนำเบื้องต้น ไม่ใช่การตรวจความปลอดภัยทางอาหาร)',
                  style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF97316),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _isScanning ? null : _runSnapAndDetect,
                    icon: const Icon(Icons.camera_alt),
                    label: Text(
                      _isScanning
                          ? 'กำลังวิเคราะห์ภาพนิ่ง...'
                          : 'ถ่ายภาพนิ่ง & ตรวจจับวัตถุดิบ',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (_showManualFallbackHint) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF3B82F6).withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF3B82F6)),
              ),
              child: const Text(
                'ℹ️ ความมั่นใจต่ำกว่าเกณฑ์ (หรือเป็นของแปรรูป/กระป๋อง) สามารถค้นหาหรือจิ้มเลือกวัตถุดิบด้านล่างได้ทันทีครับ',
                style: TextStyle(fontSize: 13, color: Colors.white),
              ),
            ),
          ],

          if (_ambiguousItems.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withOpacity(0.15),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '🤔 AI ไม่แน่ใจ ช่วยกดยืนยันหน่อยครับ (Top-2 Disambiguation):',
                    style: TextStyle(
                      color: Color(0xFFFBBF24),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ..._ambiguousItems.map((amb) {
                    final first =
                        widget.catalog.findFreshById(amb.primaryCanonicalId);
                    final second =
                        widget.catalog.findFreshById(amb.secondaryCanonicalId);
                    return Wrap(
                      spacing: 8,
                      children: [
                        ElevatedButton(
                          onPressed: () =>
                              _resolveAmbiguous(amb, amb.primaryCanonicalId),
                          child: Text(
                            '${first?.icon ?? ''} ${first?.nameTh ?? amb.primaryCanonicalId}',
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () =>
                              _resolveAmbiguous(amb, amb.secondaryCanonicalId),
                          child: Text(
                            '${second?.icon ?? ''} ${second?.nameTh ?? amb.secondaryCanonicalId}',
                          ),
                        ),
                        TextButton(
                          onPressed: () => _resolveAmbiguous(amb, null),
                          child: const Text('ลบออก'),
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ),
          ],

          // Confirmed Ingredients with Per-Ingredient Rough Portion & Prep State
          const SizedBox(height: 20),
          Text(
            '✅ วัตถุดิบที่ยืนยันแล้ว (${_confirmedMap.length} รายการ)',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ..._confirmedMap.values.map((ing) {
            return Card(
              color: const Color(0xFF27272A),
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          ing.nameTh,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setState(
                            () => _confirmedMap.remove(ing.canonicalId),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: RoughPortion.values.map((p) {
                        final selected = ing.portion == p;
                        return ChoiceChip(
                          selected: selected,
                          label: Text('ปริมาณ: ${p.labelTh}'),
                          onSelected: (_) {
                            setState(() {
                              _confirmedMap[ing.canonicalId] =
                                  ing.copyWith(portion: p);
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            );
          }),

          // Manual Search & Quick Tap
          const SizedBox(height: 20),
          TextField(
            decoration: InputDecoration(
              hintText: 'ค้นหาวัตถุดิบ (เช่น หมูสับ, กะหล่ำ)...',
              prefixIcon: const Icon(Icons.search),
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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: filteredCatalog.map((item) {
              final isSelected = _confirmedMap.containsKey(item.id);
              return FilterChip(
                selected: isSelected,
                label: Text('${item.icon} ${item.nameTh}'),
                onSelected: (sel) => _toggleQuickTapIngredient(item, sel),
              );
            }).toList(),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            height: 56,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                widget.onApply(_confirmedMap.values.toList());
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.check),
              label: Text(
                'ยืนยันวัตถุดิบ (${_confirmedMap.length} อย่าง) ➔ จับคู่เมนู',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
