import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// Monochrome line-art Chef Cat mascot + spoken script bubble matching Figma `07` & `08`.
class BuddyChefBanner extends StatefulWidget {
  const BuddyChefBanner({
    super.key,
    required this.personaLabel,
    required this.message,
    this.isSpeaking = false,
  });

  final String personaLabel;
  final String message;
  final bool isSpeaking;

  @override
  State<BuddyChefBanner> createState() => _BuddyChefBannerState();
}

class _BuddyChefBannerState extends State<BuddyChefBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bobController;

  @override
  void initState() {
    super.initState();
    _bobController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    if (widget.isSpeaking) {
      _bobController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant BuddyChefBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSpeaking && !_bobController.isAnimating) {
      _bobController.repeat(reverse: true);
    } else if (!widget.isSpeaking && _bobController.isAnimating) {
      _bobController.stop();
      _bobController.value = 0;
    }
  }

  @override
  void dispose() {
    _bobController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        AnimatedBuilder(
          animation: _bobController,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(0, -3.5 * _bobController.value),
              child: child,
            );
          },
          child: SizedBox(
            width: 72,
            height: 72,
            child: CustomPaint(
              painter: _ChefCatPainter(isSpeaking: widget.isSpeaking),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      widget.personaLabel,
                      style: AppTypography.labelBold.copyWith(
                        fontSize: 10.5,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                    if (widget.isSpeaking) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.graphic_eq_rounded,
                        size: 13,
                        color: AppColors.inkPrimary,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '"${widget.message}"',
                  style: AppTypography.bodySmall.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.inkPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChefCatPainter extends CustomPainter {
  const _ChefCatPainter({required this.isSpeaking});

  final bool isSpeaking;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = AppColors.inkPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillWhite = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final w = size.width;
    final h = size.height;

    // Chef Hat
    final hatRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.28, h * 0.08, w * 0.44, h * 0.19),
      const Radius.circular(8),
    );
    canvas.drawRRect(hatRect, fillWhite);
    canvas.drawRRect(hatRect, stroke);

    // Cat Ears
    final leftEar = Path()
      ..moveTo(w * 0.25, h * 0.34)
      ..lineTo(w * 0.22, h * 0.20)
      ..lineTo(w * 0.36, h * 0.27);
    final rightEar = Path()
      ..moveTo(w * 0.75, h * 0.34)
      ..lineTo(w * 0.78, h * 0.20)
      ..lineTo(w * 0.64, h * 0.27);
    canvas.drawPath(leftEar, fillWhite);
    canvas.drawPath(leftEar, stroke);
    canvas.drawPath(rightEar, fillWhite);
    canvas.drawPath(rightEar, stroke);

    // Head
    final head = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.43),
      width: w * 0.52,
      height: h * 0.36,
    );
    canvas.drawOval(head, fillWhite);
    canvas.drawOval(head, stroke);

    // Eyes
    final eyePaint = Paint()..color = AppColors.inkPrimary;
    canvas.drawCircle(Offset(w * 0.41, h * 0.41), 2.3, eyePaint);
    canvas.drawCircle(Offset(w * 0.59, h * 0.41), 2.3, eyePaint);

    // Smile / speaking mouth
    if (isSpeaking) {
      canvas.drawCircle(Offset(w * 0.5, h * 0.50), 3.0, stroke);
    } else {
      final smile = Path()
        ..moveTo(w * 0.45, h * 0.49)
        ..quadraticBezierTo(w * 0.5, h * 0.54, w * 0.55, h * 0.49);
      canvas.drawPath(smile, stroke);
    }

    // Body / Apron
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.30, h * 0.61, w * 0.40, h * 0.31),
      const Radius.circular(10),
    );
    canvas.drawRRect(body, fillWhite);
    canvas.drawRRect(body, stroke);

    // Tiny frying pan on the right
    canvas.drawLine(
      Offset(w * 0.68, h * 0.72),
      Offset(w * 0.88, h * 0.68),
      stroke,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.85, h * 0.68),
        width: w * 0.20,
        height: h * 0.09,
      ),
      stroke,
    );

    // Single warm amber flame accent under pan
    final flame = Paint()
      ..color = AppColors.heatAmber
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w * 0.85, h * 0.80), 3.5, flame);
  }

  @override
  bool shouldRepaint(covariant _ChefCatPainter oldDelegate) =>
      oldDelegate.isSpeaking != isSpeaking;
}
