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
    _remainingSeconds = widget.recipe.steps[_currentStepIndex].timerSeconds;
  }

  void _toggleTimer() {
    if (_isTimerRunning) {
      _countdownTimer?.cancel();
      setState(() => _isTimerRunning = false);
      return;
    }

    if (_remainingSeconds <= 0) {
      _remainingSeconds = widget.recipe.steps[_currentStepIndex].timerSeconds;
    }

    setState(() => _isTimerRunning = true);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 1) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
        HapticFeedback.heavyImpact();
        setState(() {
          _remainingSeconds = 0;
          _isTimerRunning = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: Color(0xFF10B981),
              content: Text(
                '⏰ ครบเวลาแล้ว! เช็กสีและลักษณะอาหารตามกล่องจุดสังเกตความสุกได้เลยครับ',
              ),
            ),
          );
        }
      }
    });
  }

  void _resetTimer() {
    _countdownTimer?.cancel();
    setState(() {
      _isTimerRunning = false;
      _remainingSeconds = widget.recipe.steps[_currentStepIndex].timerSeconds;
    });
  }

  String _formatMinSec(int totalSeconds) {
    final int m = totalSeconds ~/ 60;
    final int s = totalSeconds % 60;
    final String mm = m.toString().padLeft(2, '0');
    final String ss = s.toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  void _showTasteFixerSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF27272A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.build_circle_outlined, color: Color(0xFFF97316)),
                  SizedBox(width: 8),
                  Text(
                    '🆘 ตัวช่วยกู้ชีพเวลาปรุงรสพลาด (Taste Fixer)',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (widget.recipe.tasteFixers.isEmpty)
                const Text('ไม่มีทริคแก้รสเพิ่มเติมสำหรับเมนูนี้')
              else
                ...widget.recipe.tasteFixers.map((tf) {
                  return Card(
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
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '✅ วิธีแก้: ${tf.solutionTh}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  void _showFinishMealDialog() {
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
            Text(
              'เมนู: ${widget.recipe.nameTh} (${widget.servings} จาน)',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              '🔥 พลังงานมื้อนี้: ~${scaledNut.totalCalories} kcal (โปรตีน ${scaledNut.totalProteinG}g)',
              style: const TextStyle(color: Color(0xFF10B981), fontSize: 15),
            ),
            if (leftoverRecipes.isNotEmpty) ...[
              const Divider(height: 24, color: Colors.white24),
              const Text(
                '♻️ มีวัตถุดิบเหลือครึ่งถุงใช่ไหม? มื้อหน้าทำเมนูนี้ต่อได้เลย:',
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFFFBBF24),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              ...leftoverRecipes.map(
                (lr) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• ${lr.nameTh} (${lr.cookTimeMinutes} นาที)'),
                ),
              ),
            ],
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF97316),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            child: const Text('กลับไปหน้าเมนู'),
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
        title: Text('ขั้นตอนที่ ${_currentStepIndex + 1} / ${steps.length}'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFFBBF24),
              ),
              onPressed: _showTasteFixerSheet,
              icon: const Icon(Icons.sos),
              label: const Text(
                'แก้รสพลาด',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Progress indicator
          LinearProgressIndicator(
            value: (_currentStepIndex + 1) / steps.length,
            minHeight: 8,
            backgroundColor: Colors.white12,
            color: const Color(0xFFF97316),
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 24),

          // Step Title (Giant Kitchen Font)
          Text(
            'ขั้นที่ ${step.stepNumber}: ${step.titleTh}',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),

          // Main Instruction Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFF27272A),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              step.instructionTh,
              style: const TextStyle(
                fontSize: 19,
                height: 1.5,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Visual Cue Box (จุดสังเกตความสุกสำหรับคนทำอาหารไม่เป็น)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withOpacity(0.15),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF10B981)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('👀 ', style: TextStyle(fontSize: 22)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'จุดสังเกตว่าสุก/ใช้ได้แล้ว (Visual Cue):',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF34D399),
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        step.visualCueTh,
                        style: const TextStyle(fontSize: 16, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Warning Tip Box
          if (step.warningTipTh.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.6)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('⚠️ ', style: TextStyle(fontSize: 18)),
                  Expanded(
                    child: Text(
                      step.warningTipTh,
                      style: const TextStyle(
                        fontSize: 15,
                        color: Color(0xFFFDE68A),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Built-in Countdown Timer
          if (step.timerSeconds > 0) ...[
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFF1F1F22),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: _isTimerRunning
                      ? const Color(0xFFF97316)
                      : Colors.white24,
                  width: _isTimerRunning ? 2 : 1,
                ),
              ),
              child: Column(
                children: [
                  const Text(
                    '⏱️ ตัวจับเวลาประจำขั้นตอนนี้',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _formatMinSec(_remainingSeconds),
                    style: TextStyle(
                      fontSize: 44,
                      fontWeight: FontWeight.bold,
                      color: _isTimerRunning
                          ? const Color(0xFFF97316)
                          : Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        height: 54,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isTimerRunning
                                ? const Color(0xFFD97706)
                                : const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                          ),
                          onPressed: _toggleTimer,
                          icon: Icon(
                            _isTimerRunning ? Icons.pause : Icons.play_arrow,
                          ),
                          label: Text(
                            _isTimerRunning ? 'พักเวลา' : 'เริ่มจับเวลา',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        height: 54,
                        child: OutlinedButton.icon(
                          onPressed: _resetTimer,
                          icon: const Icon(Icons.replay),
                          label: const Text('รีเซ็ต'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      // Oversized Wet-Hand Navigation Buttons (64px height)
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (_currentStepIndex > 0) ...[
                Expanded(
                  child: SizedBox(
                    height: 62,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          _currentStepIndex--;
                          _loadStepTimer();
                        });
                      },
                      icon: const Icon(Icons.arrow_back),
                      label: const Text(
                        'ย้อนกลับ',
                        style: TextStyle(fontSize: 17),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 62,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isLastStep
                          ? const Color(0xFF10B981)
                          : const Color(0xFFF97316),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () {
                      if (isLastStep) {
                        _countdownTimer?.cancel();
                        _showFinishMealDialog();
                      } else {
                        setState(() {
                          _currentStepIndex++;
                          _loadStepTimer();
                        });
                      }
                    },
                    icon: Icon(
                      isLastStep ? Icons.celebration : Icons.arrow_forward,
                    ),
                    label: Text(
                      isLastStep ? '🎉 ทำเสร็จแล้ว!' : 'ขั้นตอนถัดไป ➔',
                      style: const TextStyle(
                        fontSize: 18,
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
