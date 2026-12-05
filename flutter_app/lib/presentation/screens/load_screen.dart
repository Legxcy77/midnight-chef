import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../providers/app_providers.dart';
import 'my_kitchen_screen.dart';
import 'recipe_discovery_screen.dart';

/// Entry screen matching Figma `00 Load Screen (4:2)` Clean White Editorial design.
/// Routes first-time users to [MyKitchenScreen] (Setup Gate) before [RecipeDiscoveryScreen].
class LoadScreen extends ConsumerWidget {
  const LoadScreen({
    super.key,
    this.nextScreenBuilder,
  });

  final WidgetBuilder? nextScreenBuilder;

  void _handleStart(BuildContext context, WidgetRef ref) {
    if (nextScreenBuilder != null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: nextScreenBuilder!),
      );
      return;
    }

    final profile = ref.read(kitchenProfileProvider).valueOrNull;
    final hasCompleted = profile?.hasCompletedKitchenSetup ?? false;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => hasCompleted
            ? const RecipeDiscoveryScreen()
            : const MyKitchenScreen(isInitialSetup: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(kitchenProfileProvider);
    final isReady = !profileAsync.isLoading;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Hero Visual + Dashed Orbit + Monochrome Ingredient Nodes
            Expanded(
              flex: 52,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFF8E9196),
                          Color(0xFFAEAFB4),
                          Color(0xFFFFFFFF),
                        ],
                        stops: [0.0, 0.58, 1.0],
                      ),
                    ),
                  ),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 28),
                      child: SizedBox(
                        width: 268,
                        height: 268,
                        child: CustomPaint(
                          painter: _BowlOrbitPainter(),
                          child: const Center(
                            child: _MinimalBowlPlate(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // 3 Monochrome circular ingredient nodes
                  const Positioned(
                    top: 96,
                    right: 112,
                    child: _OrbitNodeChip(label: 'ไข่'),
                  ),
                  const Positioned(
                    top: 184,
                    left: 42,
                    child: _OrbitNodeChip(label: 'ผัก'),
                  ),
                  const Positioned(
                    bottom: 84,
                    left: 116,
                    child: _OrbitNodeChip(label: 'หมู'),
                  ),
                  // Frosted Glass AI Pill
                  Positioned(
                    right: 24,
                    top: 196,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
                      decoration: BoxDecoration(
                        color: AppColors.inkPrimary.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'AI',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.inkPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            '12 วัตถุดิบไทย\nออฟไลน์ 100%',
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.25,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Smooth bottom white fade into editorial copy
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 96,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x00FFFFFF),
                            Color(0xEBFFFFFF),
                            Color(0xFFFFFFFF),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Editorial Headline + Subtitle + CTA
            Expanded(
              flex: 48,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ทำกินเอง',
                      style: AppTypography.displayHero,
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'ง่ายเหมือนมี',
                          style: AppTypography.displayHero.copyWith(
                            color: AppColors.inkMuted,
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'เชฟ',
                              style: AppTypography.displayHero.copyWith(
                                color: AppColors.inkMuted,
                              ),
                            ),
                            Container(
                              width: 56,
                              height: 3,
                              color: AppColors.inkPrimary,
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'ตัวช่วยทำอาหารยามดึกสำหรับมือใหม่ สแกนของในตู้เย็น พร้อมเสียงเชฟเพื่อนซี้บอกทุกขั้นแบบออฟไลน์',
                      style: AppTypography.bodyMedium.copyWith(
                        color: AppColors.inkSecondary,
                      ),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: isReady ? () => _handleStart(context, ref) : null,
                      child: Text(isReady ? 'เริ่มต้นใช้งาน' : 'กำลังเตรียมครัว...'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MinimalBowlPlate extends StatelessWidget {
  const _MinimalBowlPlate();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 196,
      height: 196,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: 158,
          height: 158,
          decoration: BoxDecoration(
            color: AppColors.surfaceSubtle,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border, width: 1.5),
          ),
          child: const Icon(
            Icons.ramen_dining_outlined,
            size: 64,
            color: AppColors.inkPrimary,
          ),
        ),
      ),
    );
  }
}

class _OrbitNodeChip extends StatelessWidget {
  const _OrbitNodeChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.inkPrimary,
        ),
      ),
    );
  }
}

class _BowlOrbitPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.43;
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    const dashCount = 36;
    const step = (2 * math.pi) / dashCount;
    for (int i = 0; i < dashCount; i++) {
      final start = i * step;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        step * 0.52,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
