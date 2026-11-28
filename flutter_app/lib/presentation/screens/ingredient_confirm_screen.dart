import 'package:flutter/material.dart';
import '../../core/utils/kitchen_scaler.dart';
import '../../domain/models/recipe_models.dart';
import '../../domain/services/snap_detect_service.dart';
import '../../domain/services/yolo_evaluation_service.dart';

class _PendingCandidate {
  final DetectedIngredient detection;
  final FreshIngredientCatalogItem catalogItem;

  const _PendingCandidate({
    required this.detection,
    required this.catalogItem,
  });
}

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
  final List<_PendingCandidate> _pendingCandidates = [];
  List<AmbiguousDetection> _ambiguousItems = [];
  bool _torchEnabled = false;
  bool _isScanning = false;
  bool _showManualFallbackHint = false;
  String? _errorMessage;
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
      _errorMessage = null;
    });

    final snapResult = await widget.snapDetectService.captureAndDetect(
      torchEnabled: _torchEnabled,
    );

    if (!mounted) return;

    if (snapResult.hasError) {
      setState(() {
        _isScanning = false;
        _errorMessage = snapResult.errorMessageTh ?? 'เกิดข้อผิดพลาดในการสแกน';
        _showManualFallbackHint = true;
      });
      return;
    }

    if (snapResult.isEmpty) {
      setState(() {
        _isScanning = false;
        _pendingCandidates.clear();
        _ambiguousItems = [];
        _showManualFallbackHint = true;
      });
      return;
    }

    final evalResult = YoloEvaluationService.evaluateDetections(
      rawDetections: snapResult.detections,
      catalog: widget.catalog,
    );

    // IMPORTANT: High-confidence detections NEVER bypass human confirmation.
    // They are staged in _pendingCandidates with userConfirmed = false until explicitly confirmed.
    final List<_PendingCandidate> staged = [];
    for (final det in evalResult.highConfidenceDetections) {
      final item = widget.catalog.findFreshByYoloClassId(det.yoloClassId);
      if (item != null && !_confirmedMap.containsKey(item.id)) {
        staged.add(_PendingCandidate(detection: det, catalogItem: item));
      }
    }

    setState(() {
      _isScanning = false;
      _pendingCandidates
        ..clear()
        ..addAll(staged);
      _ambiguousItems = evalResult.ambiguousItems;
      _showManualFallbackHint = evalResult.requiresManualFallback;
    });
  }

  void _confirmCandidate(_PendingCandidate candidate) {
    final item = candidate.catalogItem;
    final defaultPrep = item.supportedPrepStates.isNotEmpty
        ? item.supportedPrepStates.first
        : PreparationState.raw;

    setState(() {
      _pendingCandidates.remove(candidate);
      _confirmedMap[item.id] = KitchenIngredient(
        canonicalId: item.id,
        nameTh: item.nameTh,
        userConfirmed: true,
        preparationState: defaultPrep,
        allergens: item.allergens,
        allergenVerified: item.allergenVerified,
        source: IngredientSource.detected,
      );
    });
  }

  void _rejectCandidate(_PendingCandidate candidate) {
    setState(() {
      _pendingCandidates.remove(candidate);
    });
  }

  void _confirmAllPending() {
    setState(() {
      for (final candidate in List<_PendingCandidate>.from(_pendingCandidates)) {
        final item = candidate.catalogItem;
        final defaultPrep = item.supportedPrepStates.isNotEmpty
            ? item.supportedPrepStates.first
            : PreparationState.raw;
        _confirmedMap[item.id] = KitchenIngredient(
          canonicalId: item.id,
          nameTh: item.nameTh,
          userConfirmed: true,
          preparationState: defaultPrep,
          allergens: item.allergens,
          allergenVerified: item.allergenVerified,
          source: IngredientSource.detected,
        );
      }
      _pendingCandidates.clear();
    });
  }

  void _resolveAmbiguous(AmbiguousDetection item, String? chosenCanonicalId) {
    setState(() {
      _ambiguousItems.remove(item);
      if (chosenCanonicalId != null) {
        final cat = widget.catalog.findFreshById(chosenCanonicalId);
        if (cat != null) {
          final defaultPrep = cat.supportedPrepStates.isNotEmpty
              ? cat.supportedPrepStates.first
              : PreparationState.raw;
          _confirmedMap[cat.id] = KitchenIngredient(
            canonicalId: cat.id,
            nameTh: cat.nameTh,
            userConfirmed: true,
            preparationState: defaultPrep,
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
        final defaultPrep = item.supportedPrepStates.isNotEmpty
            ? item.supportedPrepStates.first
            : PreparationState.raw;
        _confirmedMap[item.id] = KitchenIngredient(
          canonicalId: item.id,
          nameTh: item.nameTh,
          userConfirmed: true,
          preparationState: defaultPrep,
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
    final filteredCatalog = widget.catalog.searchFreshIngredients(_searchQuery);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Snap & Detect'),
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
              _pendingCandidates.clear();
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
              border: Border.all(
                color: const Color(0xFFF97316).withOpacity(0.5),
              ),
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
                  'แฟลช: ${_torchEnabled ? "เปิดอยู่" : "ปิดอยู่"} · ผลจาก AI เป็นเพียงคำแนะนำเบื้องต้นและไม่ถือเป็นการรับรองความปลอดภัยทางอาหาร',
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

          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFEF4444)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: Color(0xFFFCA5A5)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: Color(0xFFFCA5A5)),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (_showManualFallbackHint && _errorMessage == null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF3B82F6).withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF3B82F6)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.lightBlueAccent),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'ไม่พบวัตถุดิบที่มั่นใจพอ สามารถค้นหาหรือแตะเลือกวัตถุดิบด้านล่างได้ทันที',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Pending High-Confidence Candidates (Require Explicit Human Confirmation)
          if (_pendingCandidates.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withOpacity(0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF10B981)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'AI ตรวจพบวัตถุดิบ (รอคุณกดยืนยัน)',
                          style: TextStyle(
                            color: Color(0xFF34D399),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _confirmAllPending,
                        child: const Text('ยืนยันทั้งหมด'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ..._pendingCandidates.map((cand) {
                    final pct = (cand.detection.confidence * 100).round();
                    return Card(
                      color: const Color(0xFF18181B),
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(cand.catalogItem.nameTh),
                        subtitle: Text('ความมั่นใจของโมเดล: $pct%'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'ยืนยัน ${cand.catalogItem.nameTh}',
                              icon: const Icon(
                                Icons.check_circle,
                                color: Color(0xFF10B981),
                              ),
                              onPressed: () => _confirmCandidate(cand),
                            ),
                            IconButton(
                              tooltip: 'ปฏิเสธ ${cand.catalogItem.nameTh}',
                              icon: const Icon(
                                Icons.cancel,
                                color: Color(0xFFEF4444),
                              ),
                              onPressed: () => _rejectCandidate(cand),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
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
                    'AI ไม่แน่ใจ ช่วยกดยืนยัน (Top-2 Disambiguation):',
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
                          child: Text(first?.nameTh ?? amb.primaryCanonicalId),
                        ),
                        ElevatedButton(
                          onPressed: () =>
                              _resolveAmbiguous(amb, amb.secondaryCanonicalId),
                          child:
                              Text(second?.nameTh ?? amb.secondaryCanonicalId),
                        ),
                        TextButton(
                          onPressed: () => _resolveAmbiguous(amb, null),
                          child: const Text('ปฏิเสธ'),
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ),
          ],

          const SizedBox(height: 20),
          Text(
            'วัตถุดิบที่ยืนยันแล้ว (${_confirmedMap.length} รายการ)',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ..._confirmedMap.values.map((ing) {
            final catItem = widget.catalog.findFreshById(ing.canonicalId);
            final supportedStates =
                catItem?.supportedPrepStates ?? const [PreparationState.raw];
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
                          tooltip: 'นำ ${ing.nameTh} ออก',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setState(
                            () => _confirmedMap.remove(ing.canonicalId),
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      children: RoughPortion.values.map((p) {
                        return ChoiceChip(
                          selected: ing.portion == p,
                          label: Text(p.labelTh),
                          onSelected: (_) {
                            setState(() {
                              _confirmedMap[ing.canonicalId] =
                                  ing.copyWith(portion: p);
                            });
                          },
                        );
                      }).toList(),
                    ),
                    if (supportedStates.length > 1) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: supportedStates.map((prep) {
                          return ChoiceChip(
                            selected: ing.preparationState == prep,
                            label: Text(prep.labelTh),
                            onSelected: (_) {
                              setState(() {
                                _confirmedMap[ing.canonicalId] =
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

          const SizedBox(height: 16),
          TextField(
            decoration: InputDecoration(
              hintText: 'ค้นหาและแตะเลือกวัตถุดิบเพิ่มเติม...',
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
                label: Text(item.nameTh),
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
                'บันทึกเข้าครัว (${_confirmedMap.length} อย่าง) ➔ จับคู่เมนู',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
