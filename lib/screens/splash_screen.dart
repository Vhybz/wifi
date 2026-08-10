import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math' as math;
import '../core/providers.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'onboarding_screen.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkState();
  }

  Future<void> _checkState() async {
    // Small delay to show the beautiful animation
    await Future.delayed(const Duration(seconds: 3)); 
    
    if (!mounted) return;

    final permissions = ref.read(permissionServiceProvider);
    await permissions.requestInitialPermissions();

    if (!mounted) return;

    final supabase = ref.read(supabaseServiceProvider);
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    final onboardingDone = prefs.getBool('onboarding_done') ?? false;

    Widget nextScreen;
    if (!onboardingDone) {
      nextScreen = const OnboardingScreen();
    } else if (supabase.currentUser == null) {
      nextScreen = const LoginScreen();
    } else {
      nextScreen = const HomeScreen();
    }

    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => nextScreen),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder(
              duration: const Duration(seconds: 1),
              tween: Tween<double>(begin: 0, end: 1),
              builder: (context, double value, child) {
                return Opacity(
                  opacity: value,
                  child: Transform.scale(
                    scale: 0.8 + (0.2 * value),
                    child: child,
                  ),
                );
              },
              child: Material(
                elevation: 4,
                shape: const CircleBorder(),
                color: Colors.white,
                child: const Padding(
                  padding: EdgeInsets.all(4.0),
                  child: CircleAvatar(
                    radius: 70,
                    backgroundColor: Colors.white,
                    backgroundImage: AssetImage('assets/icon.png'),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),
            Text(
              'Wi-Fi Security Auditor',
              style: theme.textTheme.headlineMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
            ),
            const SizedBox(height: 60),
            const WifiLoader(),
            const SizedBox(height: 20),
            Text(
              'Initializing Secure Scan...',
              style: theme.textTheme.bodySmall?.copyWith(
                color: Colors.grey,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class WifiLoader extends ConsumerWidget {
  const WifiLoader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const WifiLoaderAnimation();
  }
}

class WifiLoaderAnimation extends StatefulWidget {
  const WifiLoaderAnimation({super.key});

  @override
  State<WifiLoaderAnimation> createState() => _WifiLoaderAnimationState();
}

class _WifiLoaderAnimationState extends State<WifiLoaderAnimation> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          size: const Size(60, 50),
          painter: WifiPainter(
            animationValue: _controller.value,
            color: color,
          ),
        );
      },
    );
  }
}

class WifiPainter extends CustomPainter {
  final double animationValue;
  final Color color;

  WifiPainter({required this.animationValue, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;

    final double centerX = size.width / 2;
    final double bottomY = size.height - 5;

    // Draw the dot
    canvas.drawCircle(Offset(centerX, bottomY), 3, paint..style = PaintingStyle.fill);

    // Draw the arcs
    for (int i = 1; i <= 3; i++) {
      // Calculate opacity for sequential pulse
      double opacity = 0.0;
      double start = (i - 1) * 0.2;
      double end = start + 0.4;
      
      if (animationValue >= start && animationValue <= end) {
        opacity = (animationValue - start) / 0.4;
      } else if (animationValue > end) {
        opacity = 1.0 - (animationValue - end) / (1.0 - end);
      }
      
      // Keep it within 0-1
      opacity = opacity.clamp(0.1, 1.0);
      
      final arcPaint = Paint()
        ..color = color.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0
        ..strokeCap = StrokeCap.round;

      double radius = i * 14.0;
      Rect rect = Rect.fromCircle(center: Offset(centerX, bottomY), radius: radius);
      
      // Draw 60 degree arc centered at the top
      canvas.drawArc(
        rect,
        -math.pi * 0.5 - math.pi * 0.25, // Start angle
        math.pi * 0.5, // Sweep angle
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant WifiPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue;
  }
}
