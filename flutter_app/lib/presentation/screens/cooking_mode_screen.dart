import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/services/voice_guidance_service.dart';
import '../../domain/models/recipe_models.dart';
import '../providers/app_providers.dart';
import '../widgets/buddy_chef_banner.dart';

/// Stove-Side HUD for Prep Mode (`07`), Cooking + Voice (`08`), and Victory (`09`).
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
  final VoiceGuidanceService _voice = VoiceGuidanceService();
  bool _voiceEnabled = true;
  bool _completionDialogShown = false;
  int? _lastSpokenStepIndex;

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
    _voice.dispose();
    _setWakelock(false);
    super.dispose();
  }

  void _speakStepIfNeeded(int stepIndex, CookingStep step, String persona) {
    if (_lastSpokenStepIndex == stepIndex) return;
    _lastSpokenStepIndex = stepIndex;
    _voice.playStep(
      recipeId: widget.recipe.id,
      stepNumber: step.stepNumber,
      persona: persona,
      enabled: _voiceEnabled,
    );
  }

  void _repeatVoice(CookingStep step, String persona) {
    _voice.playStep(
      recipeId: widget.recipe.id,
      stepNumber: step.stepNumber,
      persona: persona,
      enabled: true,
    );
  }

  String _formatMinSec(int totalSeconds) {
    final int safeSec = totalSeconds < 0 ? 0 : totalSeconds;
    final int m = safeSec ~/ 60;
    final int s = safeSec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  void _showPanicDrawer() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.build_circle_outlined, color: AppColors.alertCoral),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ตัวช่วยแก้ปัญหาเฉพาะหน้า (Quick Fix)',
                    style: AppTypography.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (widget.recipe.tasteFixers.isEmpty)
              const Text(
                'ไม่มีรายการแก้ปัญหาเฉพาะหน้าสำหรับเมนูนี้',
                style: AppTypography.bodySmall,
              )
            else
              ...widget.recipe.tasteFixers.map(
                (tf) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tf.problemTh,
                        style: const TextStyle(
                          color: AppColors.alertCoral,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(tf.solutionTh, style: AppTypography.bodySmall),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showCompletionDialog() {
    if (_completionDialogShown) return;
    _completionDialogShown = true;
    final totalMin =
        widget.recipe.prepTimeMinutes + widget.recipe.cookTimeMinutes;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: AppColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppColors.inkPrimary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_rounded,
                    size: 38, color: Colors.white),
              ),
              const SizedBox(height: 16),
              const Text(
                'ทำอาหารเสร็จเรียบร้อย',
                style: AppTypography.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                widget.recipe.nameTh,
                style: AppTypography.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  _VictoryStatTile(label: 'เวลาที่ใช้', value: '$totalMin นาที'),
                  const SizedBox(width: 8),
                  _VictoryStatTile(
                    label: 'ล้างจาน',
                    value: widget.recipe.isOnePan ? '1 ใบ' : 'ปกติ',
                  ),
                  const SizedBox(width: 8),
                  const _VictoryStatTile(label: 'ความสำเร็จ', value: '100%'),
                ],
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
                child: const Text('กลับหน้าหลัก'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(cookingSessionProvider);
    final persona = ref.watch(voicePersonaProvider);
    final personaLabel =
        persona == 'pro' ? 'เชฟสายเป๊ะกำลังสอน' : 'เชฟเพื่อนซี้กำลังบอก';

    final steps = widget.recipe.steps;
    if (steps.isEmpty) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: Text(widget.recipe.nameTh)),
        body: const Center(child: Text('ไม่พบขั้นตอนการทำอาหาร')),
      );
    }

    final int safeIndex = session.currentStepIndex.clamp(0, steps.length - 1);
    final CookingStep step = steps[safeIndex];
    final bool isLastStep = safeIndex == steps.length - 1;
    final bool hasTimer = step.timerSeconds != null && step.timerSeconds! > 0;
    final double progress = (safeIndex + 1) / steps.length;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _speakStepIfNeeded(safeIndex, step, persona);
      if (session.isCompleted && !_completionDialogShown) {
        _showCompletionDialog();
      }
    });

    final notifier = ref.read(cookingSessionProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, size: 28),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          step.isPrepPhase
              ? 'PREP MODE — ขั้นตอนที่ ${safeIndex + 1}/${steps.length}'
              : 'COOKING MODE — ขั้นตอนที่ ${safeIndex + 1}/${steps.length}',
          style: AppTypography.labelBold.copyWith(fontSize: 13),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              onTap: () {
                setState(() => _voiceEnabled = !_voiceEnabled);
                if (!_voiceEnabled) {
                  _voice.stop();
                } else {
                  _repeatVoice(step, persona);
                }
              },
              borderRadius: BorderRadius.circular(15),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Text(
                  _voiceEnabled ? 'เสียง: เปิด' : 'เสียง: ปิด',
                  style: AppTypography.labelBold.copyWith(fontSize: 11),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Top Progress Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: AppColors.border,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(AppColors.inkPrimary),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              children: [
                if (step.isPrepPhase) ...[
                  // Figma 07 Prep Mode Safety Banner
                  if (step.warningTipTh.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.safetyAmberBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.safetyAmberBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.shield_outlined,
                              size: 18, color: AppColors.safetyAmber),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              step.warningTipTh,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.safetyAmber,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border:
                          Border.all(color: AppColors.inkPrimary, width: 1.4),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(step.titleTh, style: AppTypography.titleMedium),
                        const SizedBox(height: 8),
                        Text(step.instructionTh,
                            style: AppTypography.bodyMedium),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.visibility_outlined,
                                  size: 16, color: AppColors.inkSecondary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  step.visualCueTh,
                                  style: AppTypography.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  // Figma 08 Stove-Side Glanceable HUD
                  if (step.heatControl != null) ...[
                    Center(
                      child: _HeatControlCard(heatControl: step.heatControl!),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Text(
                    step.titleTh,
                    textAlign: TextAlign.center,
                    style: AppTypography.headlineLarge.copyWith(fontSize: 22),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    step.instructionTh,
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMedium.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    step.visualCueTh,
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMedium
                        .copyWith(color: AppColors.inkSecondary),
                  ),
                  if (step.completionConditionTh.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'เสร็จเมื่อ: ${step.completionConditionTh}',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySmall
                          .copyWith(color: AppColors.readyGreen),
                    ),
                  ],
                  if (hasTimer) ...[
                    const SizedBox(height: 22),
                    Center(
                      child: _CircularTimerDial(
                        remainingSeconds: session.remainingSeconds,
                        totalSeconds: step.timerSeconds!,
                        isRunning: session.isTimerRunning,
                        formattedTime: _formatMinSec(session.remainingSeconds),
                        onToggle: notifier.startOrPauseTimer,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: notifier.addOneMinute,
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('+1 นาที'),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: notifier.resetTimer,
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('รีเซ็ต'),
                        ),
                      ],
                    ),
                  ],
                ],

                const SizedBox(height: 20),

                // Buddy Chef Mascot + Speech Bubble
                ValueListenableBuilder<bool>(
                  valueListenable: _voice.isSpeaking,
                  builder: (context, speaking, _) {
                    return BuddyChefBanner(
                      personaLabel: personaLabel,
                      message: step.speechTextForPersona(persona),
                      isSpeaking: speaking,
                    );
                  },
                ),
              ],
            ),
          ),

          // Giant Two-Button Bottom Thumb Dock (+ Always-Visible Quick Fix)
          Container(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            decoration: const BoxDecoration(
              color: AppColors.background,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: step.isPrepPhase
                ? FilledButton(
                    onPressed: notifier.nextStep,
                    child: const Text('เตรียมครบแล้ว ➔ เริ่มทำอาหาร'),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.recipe.tasteFixers.isNotEmpty) ...[
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(190, 36),
                            backgroundColor: AppColors.alertCoralBg,
                            foregroundColor: AppColors.alertCoral,
                            side: const BorderSide(
                                color: AppColors.alertCoralBorder),
                          ),
                          onPressed: _showPanicDrawer,
                          child: const Text('แก้ปัญหาด่วน'),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: OutlinedButton(
                              onPressed: () => _repeatVoice(step, persona),
                              child: const Text('พูดซ้ำ'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 6,
                            child: FilledButton(
                              onPressed: isLastStep
                                  ? notifier.completeSession
                                  : notifier.nextStep,
                              child: Text(
                                isLastStep ? 'ทำเสร็จแล้ว' : 'ขั้นตอนถัดไป',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _HeatControlCard extends StatelessWidget {
  final HeatControl heatControl;

  const _HeatControlCard({required this.heatControl});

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
    late final String title;
    if (heatControl.type == 'celsius_timer' && heatControl.celsius != null) {
      title = 'ตั้งอุณหภูมิ: ${heatControl.celsius}°C';
    } else if (heatControl.type == 'watt_timer' && heatControl.watts != null) {
      title = 'กำลังไฟไมโครเวฟ: ${heatControl.watts}W';
    } else {
      title = 'ระดับไฟเตา: ${_stoveLevelLabel(heatControl.level)}';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.heatAmberBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.heatAmber),
      ),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: AppColors.heatAmber,
        ),
      ),
    );
  }
}

class _CircularTimerDial extends StatelessWidget {
  const _CircularTimerDial({
    required this.remainingSeconds,
    required this.totalSeconds,
    required this.isRunning,
    required this.formattedTime,
    required this.onToggle,
  });

  final int remainingSeconds;
  final int totalSeconds;
  final bool isRunning;
  final String formattedTime;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final progress = totalSeconds > 0
        ? (remainingSeconds / totalSeconds).clamp(0.0, 1.0)
        : 0.0;

    return InkWell(
      onTap: onToggle,
      customBorder: const CircleBorder(),
      child: SizedBox(
        width: 184,
        height: 184,
        child: CustomPaint(
          painter: _TimerDialPainter(progress: progress),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(formattedTime, style: AppTypography.timerDisplay),
              const SizedBox(height: 4),
              Text(
                isRunning ? 'แตะเพื่อหยุดชั่วคราว' : 'แตะเพื่อเริ่มจับเวลา',
                style: AppTypography.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimerDialPainter extends CustomPainter {
  const _TimerDialPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 6;

    final trackPaint = Paint()
      ..color = AppColors.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8;

    final fillBg = Paint()
      ..color = AppColors.surfaceSubtle
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, radius, fillBg);
    canvas.drawCircle(center, radius, trackPaint);

    final activePaint = Paint()
      ..color = AppColors.inkPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _TimerDialPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _VictoryStatTile extends StatelessWidget {
  const _VictoryStatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(value, style: AppTypography.titleMedium),
            const SizedBox(height: 2),
            Text(label, style: AppTypography.bodySmall.copyWith(fontSize: 10.5)),
          ],
        ),
      ),
    );
  }
}
