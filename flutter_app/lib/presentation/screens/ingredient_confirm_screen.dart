import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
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

/// Snap & Detect scanner + Human-in-the-loop confirmation matching Figma `04` & `05`.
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

    // High-confidence detections NEVER bypass human confirmation.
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

  void _toggleQuickTapIngredient(
      FreshIngredientCatalogItem item, bool selected) {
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
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('สแกน & ยืนยันวัตถุดิบ', style: AppTypography.titleMedium),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, size: 28),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'เปิด/ปิดไฟแฟลช (Torch)',
            icon: Icon(
              _torchEnabled ? Icons.flash_on : Icons.flash_off,
              color: _torchEnabled ? AppColors.heatAmber : AppColors.inkSecondary,
            ),
            onPressed: () => setState(() => _torchEnabled = !_torchEnabled),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                // 1. Figma 04 Snap & Detect Viewfinder Card
                Container(
                  height: 228,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF282522), Color(0xFF141210)],
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Rounded Scan Frame
                      Positioned.fill(
                        top: 20,
                        bottom: 72,
                        left: 28,
                        right: 28,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.45),
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                height: 2,
                                margin: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.white.withValues(alpha: 0.5),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _isScanning
                                    ? 'กำลังวิเคราะห์วัตถุดิบแบบออฟไลน์...'
                                    : 'เล็งกล้องไปที่วัตถุดิบ 12 ชนิดในตู้เย็น',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Bottom Shutter Action inside viewfinder
                      Positioned(
                        bottom: 14,
                        left: 20,
                        right: 20,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.inkPrimary,
                            minimumSize: const Size.fromHeight(44),
                          ),
                          onPressed: _isScanning ? null : _runSnapAndDetect,
                          icon: _isScanning
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.camera_alt_outlined, size: 18),
                          label: const Text('ถ่ายภาพนิ่ง & ตรวจจับวัตถุดิบ'),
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
                      color: AppColors.alertCoralBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.alertCoralBorder),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        color: AppColors.alertCoral,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],

                if (_showManualFallbackHint) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.safetyAmberBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.safetyAmberBorder),
                    ),
                    child: const Text(
                      'ภาพอาจแสงน้อยหรือไม่ชัดเจน — สามารถจิ้มเลือกวัตถุดิบด้านล่างเพิ่มเติมได้ทันที',
                      style: TextStyle(
                        color: AppColors.safetyAmber,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],

                // 2. Pending High-Confidence Detections (Require Human Confirmation)
                if (_pendingCandidates.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'AI ตรวจพบวัตถุดิบ (รอคุณกดยืนยัน)',
                          style: AppTypography.titleMedium,
                        ),
                      ),
                      TextButton(
                        onPressed: _confirmAllPending,
                        child: const Text('ยืนยันทั้งหมด'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ..._pendingCandidates.map((candidate) {
                    final pct =
                        (candidate.detection.confidence * 100).round();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  candidate.catalogItem.nameTh,
                                  style: AppTypography.titleMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'มั่นใจ $pct%',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.readyGreen,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'ไม่เอา ${candidate.catalogItem.nameTh}',
                            onPressed: () => _rejectCandidate(candidate),
                            icon: const Icon(Icons.close,
                                color: AppColors.inkSecondary),
                          ),
                          const SizedBox(width: 4),
                          IconButton.filled(
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.inkPrimary,
                              foregroundColor: Colors.white,
                            ),
                            tooltip: 'ยืนยัน ${candidate.catalogItem.nameTh}',
                            onPressed: () => _confirmCandidate(candidate),
                            icon: const Icon(Icons.check, size: 18),
                          ),
                        ],
                      ),
                    );
                  }),
                ],

                // 3. Ambiguous Top-2 Disambiguation Cards
                if (_ambiguousItems.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Text(
                    'ไม่แน่ใจระหว่าง 2 อย่างนี้ กรุณาเลือก',
                    style: AppTypography.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  ..._ambiguousItems.map((item) {
                    final top1 = widget.catalog.findFreshById(item.primaryCanonicalId);
                    final top2 = widget.catalog.findFreshById(item.secondaryCanonicalId);
                    final pct = (item.rawDetection.confidence * 100).round();

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.safetyAmberBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: AppColors.safetyAmberBorder,
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ระบบไม่แน่ใจ ($pct%) — ช่วยเลือกให้หน่อย:',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.safetyAmber,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              if (top1 != null)
                                Expanded(
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size.fromHeight(44),
                                    ),
                                    onPressed: () =>
                                        _resolveAmbiguous(item, top1.id),
                                    child: Text(top1.nameTh),
                                  ),
                                ),
                              if (top1 != null && top2 != null)
                                const SizedBox(width: 10),
                              if (top2 != null)
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      minimumSize: const Size.fromHeight(44),
                                    ),
                                    onPressed: () =>
                                        _resolveAmbiguous(item, top2.id),
                                    child: Text(top2.nameTh),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () => _resolveAmbiguous(item, null),
                              child: const Text(
                                'ปฏิเสธ',
                                style: TextStyle(color: AppColors.alertCoral),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],

                // 4. Confirmed Ingredients List
                const SizedBox(height: 20),
                Text(
                  'วัตถุดิบที่ยืนยันแล้ว (${_confirmedMap.length} รายการ)',
                  style: AppTypography.titleMedium,
                ),
                const SizedBox(height: 8),
                if (_confirmedMap.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Text(
                      'ยังไม่มีวัตถุดิบที่ยืนยัน — กดสแกนด้านบนหรือเลือกเพิ่มด้านล่าง',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySmall,
                    ),
                  )
                else
                  ..._confirmedMap.values.map((ing) {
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
                                onPressed: () => setState(
                                    () => _confirmedMap.remove(ing.canonicalId)),
                                icon: const Icon(Icons.close,
                                    size: 18, color: AppColors.inkSecondary),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            children: RoughPortion.values.map((p) {
                              return ChoiceChip(
                                selected: ing.portion == p,
                                label: Text(p.labelTh),
                                onSelected: (_) => setState(() {
                                  _confirmedMap[ing.canonicalId] =
                                      ing.copyWith(portion: p);
                                }),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    );
                  }),

                // 5. Quick-Tap Manual Additions
                const SizedBox(height: 20),
                const Text('เพิ่มวัตถุดิบที่ตกหล่นเอง',
                    style: AppTypography.titleMedium),
                const SizedBox(height: 8),
                TextField(
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'ค้นหาวัตถุดิบ...',
                    hintStyle: AppTypography.bodySmall,
                    prefixIcon:
                        const Icon(Icons.search, color: AppColors.inkSecondary),
                    filled: true,
                    fillColor: AppColors.surfaceSubtle,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: filteredCatalog.map((item) {
                    final selected = _confirmedMap.containsKey(item.id);
                    return FilterChip(
                      selected: selected,
                      label: Text(item.nameTh),
                      onSelected: (val) => _toggleQuickTapIngredient(item, val),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            decoration: const BoxDecoration(
              color: AppColors.background,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: FilledButton(
              onPressed: () {
                widget.onApply(_confirmedMap.values.toList());
                Navigator.of(context).pop();
              },
              child: Text('บันทึกเข้าครัว (${_confirmedMap.length} รายการ)'),
            ),
          ),
        ],
      ),
    );
  }
}
