import 'package:flutter/material.dart';
import '../../domain/models/recipe_models.dart';
import '../../domain/services/yolo_evaluation_service.dart';

class IngredientConfirmScreen extends StatefulWidget {
  final IngredientsCatalog catalog;
  final Set<String> initialConfirmedIds;
  final List<AmbiguousDetection> initialAmbiguousItems;
  final void Function(Set<String> confirmedIds) onApply;

  const IngredientConfirmScreen({
    super.key,
    required this.catalog,
    required this.initialConfirmedIds,
    this.initialAmbiguousItems = const [],
    required this.onApply,
  });

  @override
  State<IngredientConfirmScreen> createState() =>
      _IngredientConfirmScreenState();
}

class _IngredientConfirmScreenState extends State<IngredientConfirmScreen> {
  late Set<String> _confirmedIds;
  late List<AmbiguousDetection> _ambiguousItems;

  @override
  void initState() {
    super.initState();
    _confirmedIds = Set<String>.from(widget.initialConfirmedIds);
    _ambiguousItems = List<AmbiguousDetection>.from(widget.initialAmbiguousItems);
  }

  /// จำลองการกดถ่ายรูปสแกนตู้เย็นด้วยโมเดล YOLO11n (รวมทั้งเคสมั่นใจสูง >=0.70 และเคสก้ำกึ่งในถุงพลาสติก 0.45-0.69)
  void _simulateYoloCameraScan() {
    final mockDetections = [
      const RawYoloBox(classId: 3, confidence: 0.92), // ไข่ไก่ (>=0.70)
      const RawYoloBox(classId: 9, confidence: 0.84), // กระเทียม (>=0.70)
      const RawYoloBox(
        classId: 0,
        secondBestClassId: 1,
        confidence: 0.58,
      ), // หมูสับ vs หมูชิ้น (0.45 - 0.69 -> Top-2 Disambiguation)
      const RawYoloBox(
        classId: 4,
        secondBestClassId: 5,
        confidence: 0.61,
      ), // กะหล่ำปลี vs คะน้า (0.45 - 0.69 -> Top-2 Disambiguation)
    ];

    final evaluated = YoloEvaluationService.evaluateDetections(mockDetections);
    setState(() {
      _confirmedIds.addAll(evaluated.confirmedIngredientIds);
      _ambiguousItems = evaluated.ambiguousItems;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFF10B981),
        content: Text(
          '📷 YOLO11n สแกนพบวัตถุดิบมั่นใจสูง 2 ชิ้น และรอคุณช่วยยืนยัน (Top-2) 2 ชิ้น',
        ),
      ),
    );
  }

  void _resolveAmbiguous(AmbiguousDetection item, String? chosenId) {
    setState(() {
      _ambiguousItems.remove(item);
      if (chosenId != null) {
        _confirmedIds.add(chosenId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('📷 สแกน & เลือกวัตถุดิบที่มี'),
        actions: [
          TextButton.icon(
            onPressed: () {
              setState(() {
                _confirmedIds.clear();
                _ambiguousItems.clear();
              });
            },
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('ล้างทั้งหมด'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // กรอบจำลองกล้อง Snap & Detect พร้อมคำแนะนำ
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
                const Row(
                  children: [
                    Icon(Icons.camera_alt, color: Color(0xFFF97316)),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'AI Snap & Detect (On-Device YOLO11n)',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  '💡 ทริคสแกนแม่น: วางของสดแยกกันเล็กน้อยและเปิดไฟให้สว่าง หากของอยู่ในถุงพลาสติก ระบบจะขึ้นตัวเลือก Top-2 ให้คุณจิ้มยืนยัน',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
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
                    onPressed: _simulateYoloCameraScan,
                    icon: const Icon(Icons.center_focus_strong),
                    label: const Text(
                      'ถ่ายรูปสแกนวัตถุดิบ (ทดสอบ YOLO Confidence Gate)',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Zone 1: Top-2 Disambiguation (แสดงเมื่อมีความมั่นใจ 0.45 - 0.69)
          if (_ambiguousItems.isNotEmpty) ...[
            const SizedBox(height: 20),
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
                    '🤔 AI ไม่ชัวร์เพราะอยู่ในถุง/แสงเงา ช่วยจิ้มยืนยันหน่อยครับ:',
                    style: TextStyle(
                      color: Color(0xFFFBBF24),
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ..._ambiguousItems.map((amb) {
                    final first = widget.catalog.findFreshById(amb.primaryId);
                    final second = widget.catalog.findFreshById(amb.secondaryId);
                    final pct = (amb.confidence * 100).toInt();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ความมั่นใจ $pct% — ชิ้นนี้คืออะไร?',
                            style: const TextStyle(fontSize: 13, color: Colors.white70),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            children: [
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF10B981),
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () =>
                                    _resolveAmbiguous(amb, amb.primaryId),
                                child: Text(
                                  '${first?.icon ?? ''} ${first?.nameTh ?? amb.primaryId}',
                                ),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF3F3F46),
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () =>
                                    _resolveAmbiguous(amb, amb.secondaryId),
                                child: Text(
                                  '${second?.icon ?? ''} ${second?.nameTh ?? amb.secondaryId}',
                                ),
                              ),
                              TextButton(
                                onPressed: () => _resolveAmbiguous(amb, null),
                                child: const Text('ไม่ใช่ทั้งคู่ (ลบ)'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],

          // Zone 2: Confirmed Ingredients
          const SizedBox(height: 20),
          Text(
            '✅ วัตถุดิบสดที่เลือกไว้ (${_confirmedIds.length} รายการ)',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          if (_confirmedIds.isEmpty)
            const Text(
              'ยังไม่ได้เลือกวัตถุดิบ กดถ่ายรูปด้านบน หรือจิ้มเลือกจากปุ่มด้านล่างได้เลยครับ',
              style: TextStyle(color: Colors.white54),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _confirmedIds.map((id) {
                final item = widget.catalog.findFreshById(id);
                return InputChip(
                  backgroundColor: const Color(0xFF10B981).withOpacity(0.25),
                  side: const BorderSide(color: Color(0xFF10B981)),
                  label: Text(
                    '${item?.icon ?? '🥘'} ${item?.nameTh ?? id}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onDeleted: () {
                    setState(() {
                      _confirmedIds.remove(id);
                    });
                  },
                );
              }).toList(),
            ),

          // Zone 3: Quick Tap Grid (จิ้มเลือกเองตอนขี้เกียจถ่ายรูป)
          const SizedBox(height: 24),
          const Text(
            '👆 จิ้มเลือกวัตถุดิบเอง (Quick Tap — หมู + ไข่ + ผัก 12 ชนิด)',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: widget.catalog.freshIngredients.map((ing) {
              final bool isSelected = _confirmedIds.contains(ing.id);
              return FilterChip(
                selected: isSelected,
                selectedColor: const Color(0xFFF97316).withOpacity(0.3),
                checkmarkColor: const Color(0xFFF97316),
                label: Text(
                  '${ing.icon} ${ing.nameTh}',
                  style: const TextStyle(fontSize: 15),
                ),
                onSelected: (selected) {
                  setState(() {
                    if (selected) {
                      _confirmedIds.add(ing.id);
                    } else {
                      _confirmedIds.remove(ing.id);
                    }
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 32),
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
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () {
                widget.onApply(_confirmedIds);
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.restaurant_menu),
              label: Text(
                'ยืนยันวัตถุดิบ (${_confirmedIds.length} อย่าง) ➔ ดูเมนูที่ทำได้',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

