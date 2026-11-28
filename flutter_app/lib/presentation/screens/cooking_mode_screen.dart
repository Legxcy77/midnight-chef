import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../core/utils/kitchen_scaler.dart';
import '../../domain/models/recipe_models.dart';
import '../providers/app_providers.dart';

class CookingModeScreen extends ConsumerStatefulWidget {
  final Recipe recipe;
  final int servings;
  final List<Recipe> allRecipes;

  const CookingModeScreen({
    super.key,
    required this.recipe,
    required this.servings,
    required this.allRecipes,
  });

  @override
  ConsumerState<CookingModeScreen> createState() => _CookingModeScreenState();
}

class _CookingModeScreenState extends ConsumerState<CookingModeScreen>
    with WidgetsBindingObserver {
  bool _completionDialogShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setWakelock(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(cookingSessionProvider.notifier)
          .startOrResumeSession(widget.recipe);
    });
  }

  Future<void> _setWakelock(bool enabled) async {
    try {
      if (enabled) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {
      // Ignore platform channel errors in headless widget tests.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(cookingSessionProvider.notifier).syncWithClock();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _setWakelock(false);
    super.dispose();
  }

  String _formatMinSec(int totalSeconds) {
    final int safeSec = totalSeconds < 0 ? 0 : totalSeconds;
    final int m = safeSec ~/ 60;
    final int s = safeSec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  void _showPanicDrawer() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF27272A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.build_circle_outlined, color: Color(0xFFF97316)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ตัวช่วยแก้ปัญหาเฉพาะหน้า (Quick Fix)',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (widget.recipe.tasteFixers.isEmpty)
              const Text('ไม่มีรายการแก้ปัญหาเฉพาะหน้าสำหรับเมนูนี้')
            else
              ...widget.recipe.tasteFixers.map(
                (tf) => Card(
                  color: const Color(0xFF18181B),
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const Icon(
                      Icons.warning_amber_rounded,
                      color: Color(0xFFFBBF24),
                    ),
                    title: Text(
                      tf.problemTh,
                      style: const TextStyle(
                        color: Color(0xFFFBBF24),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(tf.solutionTh),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showCompletionDialog() {
    if (_completionDialogShown || !mounted) return;
    _completionDialogShown = true;

    final scaledNut = KitchenScaler.calculateScaledNutrition(
      widget.recipe.nutritionPerServing,
      widget.servings,
    );
    final leftoverRecipes = widget.allRecipes
        .where((r) => widget.recipe.leftoverChainRecipeIds.contains(r.id))
        .toList();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF27272A),
        title: const Row(
          children: [
            Icon(Icons.celebration_outlined, color: Color(0xFF10B981)),
            SizedBox(width: 8),
            Expanded(child: Text('ทำอาหารเสร็จเรียบร้อย')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${widget.recipe.nameTh} (${widget.servings} จาน)'),
            const SizedBox(height: 8),
            Text(
              'พลังงานประมาณ: ~${scaledNut.totalCalories} kcal (โปรตีน ${scaledNut.totalProteinG}g)',
              style: const TextStyle(color: Color(0xFF10B981)),
            ),
            if (leftoverRecipes.isNotEmpty) ...[
              const Divider(height: 24, color: Colors.white24),
              const Row(
                children: [
                  Icon(Icons.recycling, size: 18, color: Color(0xFFFBBF24)),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Leftover Chain (เมนูถัดไปที่ใช้ของที่เหลือ):',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFFBBF24),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ...leftoverRecipes.map((lr) => Text('• ${lr.nameTh}')),
            ],
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            child: const Text('กลับหน้าหลัก'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final steps = widget.recipe.steps;
    if (steps.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.recipe.nameTh)),
        body: const Center(
          child: Text('ไม่พบขั้นตอนการทำอาหารสำหรับเมนูนี้'),
        ),
      );
    }

    ref.listen<CookingSessionState>(cookingSessionProvider, (prev, next) {
      if (prev?.timerCompletedPrompt == false && next.timerCompletedPrompt) {
        HapticFeedback.heavyImpact();
      }
      if (prev?.isCompleted == false &&
          next.isCompleted &&
          next.activeRecipeId == widget.recipe.id) {
        _showCompletionDialog();
      }
    });

    final session = ref.watch(cookingSessionProvider);
    final notifier = ref.read(cookingSessionProvider.notifier);

    final int safeIndex = (session.activeRecipeId == widget.recipe.id &&
            session.currentStepIndex >= 0 &&
            session.currentStepIndex < steps.length)
        ? session.currentStepIndex
        : 0;
    final step = steps[safeIndex];
    final bool isLastStep = safeIndex == steps.length - 1;
    final bool isLastPrepBeforeCook =
        step.isPrepPhase && !isLastStep && !steps[safeIndex + 1].isPrepPhase;
    final bool hasTimer =
        (step.timerSeconds ?? 0) > 0 || session.remainingSeconds > 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          step.isPrepPhase
              ? 'Phase 1: เตรียมของ (ยังไม่เปิดเตา)'
              : 'Phase 2: ลงมือทำอาหาร',
        ),
        actions: [
          TextButton.icon(
            onPressed: _showPanicDrawer,
            icon: const Icon(Icons.build_circle_outlined, color: Color(0xFFFBBF24)),
            label: const Text(
              'แก้ปัญหาด่วน',
              style: TextStyle(color: Color(0xFFFBBF24)),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          LinearProgressIndicator(
            value: (safeIndex + 1) / steps.length,
            minHeight: 8,
            color: step.isPrepPhase
                ? const Color(0xFF3B82F6)
                : const Color(0xFFF97316),
          ),
          const SizedBox(height: 16),

          Align(
            alignment: Alignment.centerLeft,
            child: Chip(
              avatar: Icon(
                step.isPrepPhase
                    ? Icons.content_cut
                    : Icons.local_fire_department,
                size: 16,
                color: Colors.white,
              ),
              backgroundColor: step.isPrepPhase
                  ? const Color(0xFF1D4ED8)
                  : const Color(0xFFC2410C),
              label: Text(
                step.isPrepPhase
                    ? 'PREP MODE — ขั้นตอนที่ ${safeIndex + 1}/${steps.length}'
                    : 'COOKING MODE — ขั้นตอนที่ ${safeIndex + 1}/${steps.length}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 10),

          Text(
            step.titleTh,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 14),

          if (!step.isPrepPhase && step.heatControl != null) ...[
            _HeatControlCard(
              heatControl: step.heatControl!,
              timerSeconds: step.timerSeconds,
            ),
            const SizedBox(height: 14),
          ],

          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFF27272A),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              step.instructionTh,
              style: const TextStyle(fontSize: 18, height: 1.5),
            ),
          ),
          const SizedBox(height: 14),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withOpacity(0.15),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF10B981)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.visibility_outlined,
                      size: 18,
                      color: Color(0xFF34D399),
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'จุดสังเกตความสุก (Visual & Audio Cue)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF34D399),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(step.visualCueTh, style: const TextStyle(fontSize: 15.5)),
                if (step.completionConditionTh.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        size: 16,
                        color: Color(0xFFA7F3D0),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'เงื่อนไขผ่านขั้นนี้: ${step.completionConditionTh}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFFA7F3D0),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          if (step.warningTipTh.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withOpacity(0.5),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 18,
                    color: Color(0xFFFBBF24),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      step.warningTipTh,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFFFDE68A),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (hasTimer) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1F1F22),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: session.timerCompletedPrompt
                      ? const Color(0xFF10B981)
                      : (session.isTimerRunning
                          ? const Color(0xFFF97316)
                          : Colors.white24),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    _formatMinSec(session.remainingSeconds),
                    style: const TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (session.timerCompletedPrompt) ...[
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.alarm_on, color: Color(0xFF34D399), size: 18),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'ครบเวลาแล้ว เช็กจุดสังเกตความสุกด้านบนได้เลย',
                            style: TextStyle(
                              color: Color(0xFF34D399),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ElevatedButton.icon(
                          onPressed: notifier.addOneMinute,
                          icon: const Icon(Icons.add_alarm),
                          label: const Text('+1 นาที (ยังไม่สุก)'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: notifier.markTimerDone,
                          icon: const Icon(Icons.check),
                          label: const Text('สุกแล้ว (Done)'),
                        ),
                      ],
                    ),
                  ] else
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        ElevatedButton.icon(
                          onPressed: notifier.startOrPauseTimer,
                          icon: Icon(
                            session.isTimerRunning
                                ? Icons.pause
                                : Icons.play_arrow,
                          ),
                          label: Text(
                            session.isTimerRunning ? 'พักเวลา' : 'เริ่มจับเวลา',
                          ),
                        ),
                        OutlinedButton(
                          onPressed: notifier.addOneMinute,
                          child: const Text('+1 นาที'),
                        ),
                        OutlinedButton(
                          onPressed: notifier.resetTimer,
                          child: const Text('รีเซ็ต'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (safeIndex > 0) ...[
                Expanded(
                  child: SizedBox(
                    height: 60,
                    child: OutlinedButton.icon(
                      onPressed: notifier.previousStep,
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('ย้อนกลับ'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 60,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isLastStep
                          ? const Color(0xFF10B981)
                          : const Color(0xFFF97316),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: notifier.nextStep,
                    icon: Icon(
                      isLastStep
                          ? Icons.check_circle_outline
                          : (isLastPrepBeforeCook
                              ? Icons.local_fire_department
                              : Icons.arrow_forward),
                    ),
                    label: Text(
                      isLastStep
                          ? 'ทำเสร็จแล้ว'
                          : (isLastPrepBeforeCook
                              ? 'เตรียมครบแล้ว ➔ เริ่มทำอาหาร'
                              : 'ขั้นตอนถัดไป'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeatControlCard extends StatelessWidget {
  final HeatControl heatControl;
  final int? timerSeconds;

  const _HeatControlCard({
    required this.heatControl,
    this.timerSeconds,
  });

  String _stoveLevelLabel(String level) {
    switch (level) {
      case 'low':
        return 'ไฟอ่อน (Low)';
      case 'medium_low':
        return 'ไฟกลางค่อนอ่อน (Medium-Low)';
      case 'medium':
        return 'ไฟกลาง (Medium)';
      case 'medium_high':
        return 'ไฟกลางค่อนแรง (Medium-High)';
      case 'high':
        return 'ไฟแรง (High)';
      default:
        return level;
    }
  }

  @override
  Widget build(BuildContext context) {
    late final IconData icon;
    late final String title;

    if (heatControl.type == 'celsius_timer' && heatControl.celsius != null) {
      icon = Icons.thermostat;
      title = 'ตั้งอุณหภูมิ: ${heatControl.celsius}°C';
    } else if (heatControl.type == 'watt_timer' && heatControl.watts != null) {
      icon = Icons.microwave_outlined;
      title = 'กำลังไฟไมโครเวฟ: ${heatControl.watts}W';
    } else {
      icon = Icons.local_fire_department;
      title = 'ระดับไฟเตา: ${_stoveLevelLabel(heatControl.level)}';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF97316).withOpacity(0.15),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF97316)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFFFDBA74), size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFDBA74),
                  ),
                ),
                if (heatControl.guidanceTh.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    heatControl.guidanceTh,
                    style: const TextStyle(fontSize: 13.5, color: Colors.white70),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
