import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/utils/kitchen_scaler.dart';
import '../../domain/models/recipe_models.dart';

class CookingModeScreen extends StatefulWidget {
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
  State<CookingModeScreen> createState() => _CookingModeScreenState();
}

class _CookingModeScreenState extends State<CookingModeScreen> {
  int _currentStepIndex = 0;
  int _remainingSeconds = 0;
  bool _isTimerRunning = false;
  bool _timerCompletedPrompt = false;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _loadStepTimer();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _loadStepTimer() {
    _countdownTimer?.cancel();
    _isTimerRunning = false;
    _timerCompletedPrompt = false;
    _remainingSeconds = widget.recipe.steps[_currentStepIndex].timerSeconds ?? 0;
  }

  void _startOrToggleTimer() {
    final stepTimer = widget.recipe.steps[_currentStepIndex].timerSeconds ?? 0;
    if (stepTimer == 0 && _remainingSeconds == 0) return;

    if (_isTimerRunning) {
      _countdownTimer?.cancel();
      setState(() => _isTimerRunning = false);
      return;
    }

    if (_remainingSeconds <= 0) {
      _remainingSeconds = stepTimer;
    }

    setState(() {
      _isTimerRunning = true;
      _timerCompletedPrompt = false;
    });

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 1) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
        HapticFeedback.heavyImpact();
        setState(() {
          _remainingSeconds = 0;
          _isTimerRunning = false;
          _timerCompletedPrompt = true;
        });
      }
    });
  }

  void _addOneMinuteCheckIn() {
    _countdownTimer?.cancel();
    setState(() {
      _remainingSeconds += 60;
      _timerCompletedPrompt = false;
    });
    _startOrToggleTimer();
  }

  String _formatMinSec(int totalSeconds) {
    final int m = totalSeconds ~/ 60;
    final int s = totalSeconds % 60;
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

  void _goNextOrFinish() {
    final bool isLast = _currentStepIndex == widget.recipe.steps.length - 1;
    if (!isLast) {
      setState(() {
        _currentStepIndex++;
        _loadStepTimer();
      });
      return;
    }

    _countdownTimer?.cancel();
    final scaledNut = KitchenScaler.calculateScaledNutrition(
      widget.recipe.nutritionPerServing,
      widget.servings,
    );
    final leftoverRecipes = widget.allRecipes
        .where((r) => widget.recipe.leftoverChainRecipeIds.contains(r.id))
        .toList();

    showDialog(
      context: context,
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
    final step = steps[_currentStepIndex];
    final bool isLastStep = _currentStepIndex == steps.length - 1;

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
            value: (_currentStepIndex + 1) / steps.length,
            minHeight: 8,
            color: step.isPrepPhase
                ? const Color(0xFF3B82F6)
                : const Color(0xFFF97316),
          ),
          const SizedBox(height: 20),

          // Phase Badge
          Align(
            alignment: Alignment.centerLeft,
            child: Chip(
              backgroundColor: step.isPrepPhase
                  ? const Color(0xFF1D4ED8)
                  : const Color(0xFFC2410C),
              label: Text(
                step.isPrepPhase
                    ? 'PREP MODE — ยังไม่ต้องเปิดเตา'
                    : 'COOKING MODE — ขั้นตอนที่ ${_currentStepIndex + 1}/${steps.length}',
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

          // Dual-Unit Heat Control Card (shown only in Cook Phase)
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

          // Visual Cue & Completion Condition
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

          // Optional Step Timer with +1 min / Done check-in
          if (step.timerSeconds != null && step.timerSeconds! > 0) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1F1F22),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _timerCompletedPrompt
                      ? const Color(0xFF10B981)
                      : (_isTimerRunning ? const Color(0xFFF97316) : Colors.white24),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    _formatMinSec(_remainingSeconds),
                    style: const TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_timerCompletedPrompt) ...[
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
                          onPressed: _addOneMinuteCheckIn,
                          icon: const Icon(Icons.add_alarm),
                          label: const Text('+1 นาที (ยังไม่สุก)'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _goNextOrFinish,
                          icon: const Icon(Icons.check),
                          label: const Text('สุกแล้ว (Done)'),
                        ),
                      ],
                    ),
                  ] else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _startOrToggleTimer,
                          icon: Icon(
                            _isTimerRunning ? Icons.pause : Icons.play_arrow,
                          ),
                          label: Text(
                            _isTimerRunning ? 'พักเวลา' : 'เริ่มจับเวลา',
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton(
                          onPressed: _addOneMinuteCheckIn,
                          child: const Text('+1 นาที'),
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
              if (_currentStepIndex > 0) ...[
                Expanded(
                  child: SizedBox(
                    height: 60,
                    child: OutlinedButton(
                      onPressed: () => setState(() {
                        _currentStepIndex--;
                        _loadStepTimer();
                      }),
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
                    onPressed: _goNextOrFinish,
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
