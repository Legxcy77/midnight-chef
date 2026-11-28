import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(cookingSessionProvider.notifier)
          .startOrResumeSession(widget.recipe);
    });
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
            const Text(
              '🆘 ตัวช่วยแก้ปัญหาเฉพาะหน้า (Panic / Quick-Fix)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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
                    title: Text(
                      '❗ ${tf.problemTh}',
                      style: const TextStyle(
                        color: Color(0xFFFBBF24),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text('✅ ${tf.solutionTh}'),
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
        title: const Text('🎉 ทำอาหารเสร็จเรียบร้อย!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${widget.recipe.nameTh} (${widget.servings} จาน)'),
            const SizedBox(height: 8),
            Text(
              '🔥 พลังงานประมาณ: ~${scaledNut.totalCalories} kcal (โปรตีน ${scaledNut.totalProteinG}g)',
              style: const TextStyle(color: Color(0xFF10B981)),
            ),
            if (leftoverRecipes.isNotEmpty) ...[
              const Divider(height: 24, color: Colors.white24),
              const Text(
                '♻️ Leftover Chain (เมนูถัดไปที่ใช้ของที่เหลือ):',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFFBBF24),
                ),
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
    final bool hasTimer =
        (step.timerSeconds ?? 0) > 0 || session.remainingSeconds > 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          step.isPrepPhase
              ? '🔪 Phase 1: เตรียมของ (ยังไม่เปิดเตา)'
              : '🔥 Phase 2: ลงมือทำอาหาร',
        ),
        actions: [
          TextButton.icon(
            onPressed: _showPanicDrawer,
            icon: const Icon(Icons.sos, color: Color(0xFFFBBF24)),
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
          const SizedBox(height: 20),

          Align(
            alignment: Alignment.centerLeft,
            child: Chip(
              backgroundColor: step.isPrepPhase
                  ? const Color(0xFF1D4ED8)
                  : const Color(0xFFC2410C),
              label: Text(
                step.isPrepPhase
                    ? 'PREP MODE — ยังไม่ต้องเปิดเตา'
                    : 'COOKING MODE — ขั้นตอนที่ ${safeIndex + 1}/${steps.length}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 10),

          Text(
            step.titleTh,
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 14),

          if (!step.isPrepPhase && step.heatControl != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF97316).withOpacity(0.15),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFF97316)),
              ),
              child: Row(
                children: [
                  const Text('🌡️ ', style: TextStyle(fontSize: 22)),
                  Expanded(
                    child: Text(
                      step.heatControl!.celsius != null
                          ? 'ความร้อน: ${step.heatControl!.celsius}°C — ${step.heatControl!.guidanceTh}'
                          : 'ระดับไฟ: ${step.heatControl!.guidanceTh}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFFDBA74),
                      ),
                    ),
                  ),
                ],
              ),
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
                const Text(
                  '👀 จุดสังเกตความสุก (Visual & Audio Cue):',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF34D399),
                  ),
                ),
                const SizedBox(height: 4),
                Text(step.visualCueTh, style: const TextStyle(fontSize: 15.5)),
                if (step.completionConditionTh.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    '✅ เงื่อนไขผ่านขั้นนี้: ${step.completionConditionTh}',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFFA7F3D0),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),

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
                    const Text(
                      '⏰ ครบเวลาแล้ว! เช็กจุดสังเกตความสุกด้านบนได้เลยครับ',
                      style: TextStyle(
                        color: Color(0xFF34D399),
                        fontWeight: FontWeight.bold,
                      ),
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
                            session.isTimerRunning
                                ? 'พักเวลา'
                                : 'เริ่มจับเวลา',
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
                    child: OutlinedButton(
                      onPressed: notifier.previousStep,
                      child: const Text('⬅ ย้อนกลับ'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 60,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isLastStep
                          ? const Color(0xFF10B981)
                          : const Color(0xFFF97316),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: notifier.nextStep,
                    child: Text(
                      isLastStep ? '🎉 ทำเสร็จแล้ว!' : 'ขั้นตอนถัดไป ➔',
                      style: const TextStyle(
                        fontSize: 17,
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
