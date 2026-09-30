import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/themes/app_theme.dart';
import '../../../core/themes/seva_motion.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const Color _canopyBg = AppTheme.canopyBgLight;
  static const Color _canopySurface = Color(0xFF2B2623);
  static const Color _canopyBorder = Color(0xFF3A332F);
  static const Color _canopyTextPrimary = Color(0xFFFAF8F5);
  static const Color _canopyTextMuted = Color(0xFFCFC7BA);

  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();
    _navigationTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) {
        context.go('/check-auth');
      }
    });
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _canopyBg,
        body: Stack(
          children: [
            const Positioned.fill(
              child: CustomPaint(
                painter: _SplashBlueprintPainter(),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 32,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - 64).clamp(0, double.infinity),
                      ),
                      child: Center(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0.0, end: 1.0),
                          duration: SevaMotion.enter,
                          curve: SevaMotion.easeOut,
                          builder: (context, value, child) {
                            return Opacity(
                              opacity: value,
                              child: Transform.translate(
                                offset: Offset(0, 14 * (1 - value)),
                                child: child,
                              ),
                            );
                          },
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 88,
                                height: 88,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: _canopySurface,
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                    color: _canopyBorder,
                                    width: 1,
                                  ),
                                ),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryColor,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  padding: const EdgeInsets.all(10),
                                  child: Image.asset(
                                    'assets/images/logo.png',
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, _, _) => const Icon(
                                      LucideIcons.compass,
                                      size: 32,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 22),
                              const Text(
                                'SevaLink',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.6,
                                  color: _canopyTextPrimary,
                                  height: 1.1,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Verified specialists for everyday work',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                  color: _canopyTextMuted,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 28),
                              Container(
                                width: 44,
                                height: 2,
                                decoration: BoxDecoration(
                                  color: AppTheme.copperLight,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SplashBlueprintPainter extends CustomPainter {
  const _SplashBlueprintPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const step = 24.0;
    final linePaint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.045)
      ..strokeWidth = 1;

    for (double x = 0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = 0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    // Subtle architectural registration marks near the center band.
    final accentPaint = Paint()
      ..color = AppTheme.copperLight.withValues(alpha: 0.16)
      ..strokeWidth = 1;
    final cx = size.width / 2;
    final cy = size.height / 2;
    canvas.drawLine(
      Offset(cx - 88, cy - 110),
      Offset(cx - 72, cy - 110),
      accentPaint,
    );
    canvas.drawLine(
      Offset(cx - 88, cy - 110),
      Offset(cx - 88, cy - 94),
      accentPaint,
    );
    canvas.drawLine(
      Offset(cx + 88, cy + 110),
      Offset(cx + 72, cy + 110),
      accentPaint,
    );
    canvas.drawLine(
      Offset(cx + 88, cy + 110),
      Offset(cx + 88, cy + 94),
      accentPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
