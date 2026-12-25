import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

Color typeColor(String t) => t == 'أرشيف' ? const Color(0xFF1565C0) : t == 'صادر' ? const Color(0xFF00796B) : const Color(0xFF6A1B9A);
LinearGradient typeGradient(String t) => LinearGradient(colors: [typeColor(t), t == 'صادر' ? const Color(0xFF1565C0) : const Color(0xFFD81B60)]);

Route<T> fancyRoute<T>({required WidgetBuilder builder}) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 450),
      reverseTransitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (c, a, b) => builder(c),
      transitionsBuilder: (c, a, b, child) {
        final v = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(opacity: v, child: SlideTransition(
            position: Tween(begin: const Offset(-0.25, 0.08), end: Offset.zero).animate(v),
            child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(v), child: child)));
      });

class Logo extends StatelessWidget {
  final double size;
  const Logo({super.key, required this.size});
  @override
  Widget build(BuildContext context) => ClipOval(child: Image.asset('assets/logo.png', width: size, height: size));
}

class FloatingLogo extends StatefulWidget {
  final double size;
  const FloatingLogo({super.key, required this.size});
  @override
  State<FloatingLogo> createState() => _FloatingLogoState();
}

class _FloatingLogoState extends State<FloatingLogo> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: c,
      child: Logo(size: widget.size),
      builder: (_, child) => Transform.translate(offset: Offset(0, -8 * c.value), child: Transform.scale(scale: 1 + .04 * c.value, child: child)));
}

class GradientBg extends StatefulWidget {
  final Widget child;
  const GradientBg({super.key, required this.child});
  @override
  State<GradientBg> createState() => _GradientBgState();
}

class _GradientBgState extends State<GradientBg> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat(reverse: true);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: c,
      child: widget.child,
      builder: (_, child) => DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(
              begin: Alignment(-1 + 2 * c.value, -1),
              end: Alignment(1 - 2 * c.value, 1),
              colors: [
                Color.lerp(const Color(0xFF00796B), const Color(0xFF1565C0), c.value)!,
                Color.lerp(const Color(0xFF6A1B9A), const Color(0xFF00897B), c.value)!,
              ])),
          child: child));
}

class Splash extends StatefulWidget {
  final Widget child;
  const Splash({super.key, required this.child});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> {
  bool done = false;
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => done = true);
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
      duration: const Duration(milliseconds: 600),
      child: done
          ? widget.child
          : Scaffold(body: GradientBg(child: Center(child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1500),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.rotate(angle: (1 - v) * pi, child: Transform.scale(scale: v, child: child)),
              child: const Logo(size: 220))))));
}

// دخول متتابع للعناصر
class Appear extends StatelessWidget {
  final int index;
  final Widget child;
  const Appear({super.key, this.index = 0, required this.child});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 300 + 70 * min(index, 10)),
      curve: Curves.easeOutBack,
      child: child,
      builder: (_, v, child) => Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(0, 40 * (1 - v)), child: child)));
}

// انكماش واهتزاز خفيف عند اللمس
class Pressable extends StatefulWidget {
  final Widget child;
  const Pressable({super.key, required this.child});
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool down = false;
  @override
  Widget build(BuildContext context) => Listener(
      onPointerDown: (_) {
        HapticFeedback.selectionClick();
        setState(() => down = true);
      },
      onPointerUp: (_) => setState(() => down = false),
      onPointerCancel: (_) => setState(() => down = false),
      child: AnimatedScale(scale: down ? .95 : 1, duration: const Duration(milliseconds: 120), child: widget.child));
}

class Shake extends StatelessWidget {
  final int count;
  final Widget child;
  const Shake({super.key, required this.count, required this.child});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
      key: ValueKey(count),
      tween: Tween(begin: 0, end: count == 0 ? 0 : 1),
      duration: const Duration(milliseconds: 450),
      child: child,
      builder: (_, v, child) => Transform.translate(offset: Offset(sin(v * pi * 6) * 18 * (1 - v), 0), child: child));
}

class Stats extends StatelessWidget {
  final String type, last;
  final int count;
  const Stats({super.key, required this.type, required this.count, required this.last});
  @override
  Widget build(BuildContext context) => AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(gradient: typeGradient(type), borderRadius: BorderRadius.circular(18)),
      child: DefaultTextStyle(
          style: const TextStyle(color: Colors.white, fontSize: 16),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            TweenAnimationBuilder<int>(
                tween: IntTween(begin: 0, end: count),
                duration: const Duration(milliseconds: 800),
                builder: (_, v, __) => Text('العدد بالبرنامج: $v')),
            Text('آخر رقم بالسجل: $last'),
          ])));
}

Future<void> success(BuildContext context, String text, IconData icon, Color color) async {
  final nav = Navigator.of(context, rootNavigator: true);
  showGeneralDialog(
      context: context,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 600),
      transitionBuilder: (_, a, __, child) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.elasticOut), child: child),
      pageBuilder: (_, __, ___) => PopScope(canPop: false, child: AlertDialog(
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: color, size: 90),
            Text(text, style: const TextStyle(fontSize: 22)),
          ]))));
  await Future.delayed(const Duration(milliseconds: 1100));
  nav.pop();
}

class ExitGuard extends StatelessWidget {
  final Widget child;
  const ExitGuard({super.key, required this.child});
  @override
  Widget build(BuildContext context) => PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await showGeneralDialog<bool>(
            context: context,
            barrierDismissible: true,
            barrierLabel: 'خروج',
            transitionDuration: const Duration(milliseconds: 400),
            transitionBuilder: (_, a, __, child) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: child),
            pageBuilder: (c, _, __) => AlertDialog(
                icon: const Logo(size: 80),
                title: const Text('إغلاق البرنامج؟'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('البقاء')),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إغلاق')),
                ]));
        if (ok == true) SystemNavigator.pop();
      },
      child: child);
}
