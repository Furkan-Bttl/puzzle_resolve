import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../theme/app_theme.dart';

class _FloatingSymbol {
  double x; // 0..1 normalized
  double y; // 0..1 normalized
  final double size;
  final double rotation;
  final double speedFactor;
  final IconData? icon;
  final String? text;

  _FloatingSymbol({
    required this.x,
    required this.y,
    required this.size,
    required this.rotation,
    required this.speedFactor,
    this.icon,
    this.text,
  });
}

class PuzzleBackground extends StatefulWidget {
  final Widget child;

  const PuzzleBackground({super.key, required this.child});

  @override
  State<PuzzleBackground> createState() => _PuzzleBackgroundState();
}

class _PuzzleBackgroundState extends State<PuzzleBackground>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final List<_FloatingSymbol> _symbols;

  // Base gentle drift (pixels per second)
  static const double _baseSpeed = 8.6;
  double _targetVx = 7.0;
  double _targetVy = -5.0;

  double _vx = 7.0;
  double _vy = -5.0;
  Duration _lastTick = Duration.zero;

  @override
  void initState() {
    super.initState();
    _symbols = _generateSymbols();
    _ticker = createTicker(_onTick)..start();
  }

  List<_FloatingSymbol> _generateSymbols() {
    final rand = Random(42); // Fixed seed for balanced layout
    const icons = [
      Icons.extension_outlined,
      Icons.grid_on,
      Icons.grid_4x4,
      Icons.psychology_outlined,
      Icons.science_outlined,
      Icons.hub_outlined,
      Icons.timeline,
      Icons.water_drop_outlined,
      Icons.lightbulb_outline,
    ];
    const numbers = ['1', '3', '5', '7', '9', '?', '#'];

    final list = <_FloatingSymbol>[];
    // 5x7 jittered grid so symbols never clump together
    for (int row = 0; row < 7; row++) {
      for (int col = 0; col < 5; col++) {
        final useText = rand.nextDouble() < 0.32;
        list.add(
          _FloatingSymbol(
            x: (col + 0.15 + rand.nextDouble() * 0.7) / 5.0,
            y: (row + 0.15 + rand.nextDouble() * 0.7) / 7.0,
            size: 20 + rand.nextDouble() * 14,
            rotation: (rand.nextDouble() - 0.5) * 0.7,
            speedFactor: 0.75 + rand.nextDouble() * 0.5,
            icon: useText ? null : icons[rand.nextInt(icons.length)],
            text: useText ? numbers[rand.nextInt(numbers.length)] : null,
          ),
        );
      }
    }
    return list;
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    final dt = (elapsed - _lastTick).inMicroseconds / 1000000.0;
    _lastTick = elapsed;
    if (dt <= 0 || dt > 0.1) return;

    // Smoothly decay pointer impulse back to gentle base drift
    final decay = exp(-2.5 * dt);
    _vx = _targetVx + (_vx - _targetVx) * decay;
    _vy = _targetVy + (_vy - _targetVy) * decay;

    final size = context.size;
    if (size == null || size.width == 0 || size.height == 0) return;

    setState(() {
      for (final s in _symbols) {
        s.x = (s.x + (_vx * s.speedFactor * dt) / size.width) % 1.0;
        s.y = (s.y + (_vy * s.speedFactor * dt) / size.height) % 1.0;
        if (s.x < 0) s.x += 1.0;
        if (s.y < 0) s.y += 1.0;
      }
    });
  }

  void _onPointerMove(PointerMoveEvent event) {
    final dx = event.delta.dx;
    final dy = event.delta.dy;
    final dist = sqrt(dx * dx + dy * dy);

    // Update the persistent drift direction to match the latest swipe
    if (dist > 1.5) {
      _targetVx = (dx / dist) * _baseSpeed;
      _targetVy = (dy / dist) * _baseSpeed;
    }

    _vx = (_vx + dx * 3.2).clamp(-65.0, 65.0);
    _vy = (_vy + dy * 3.2).clamp(-65.0, 65.0);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppTheme.darkBackground : AppTheme.paperBackground;
    final symbolColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.11);

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerMove: _onPointerMove,
      child: Stack(
        children: [
          Positioned.fill(
            child: ColoredBox(
              color: bgColor,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _SymbolsPainter(_symbols, symbolColor),
                ),
              ),
            ),
          ),
          Positioned.fill(child: widget.child),
        ],
      ),
    );
  }
}

class _SymbolsPainter extends CustomPainter {
  final List<_FloatingSymbol> symbols;
  final Color symbolColor;

  _SymbolsPainter(this.symbols, this.symbolColor);

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in symbols) {
      final dx = s.x * size.width;
      final dy = s.y * size.height;

      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(s.rotation);

      final textPainter = TextPainter(
        textDirection: TextDirection.ltr,
        text: s.icon != null
            ? TextSpan(
                text: String.fromCharCode(s.icon!.codePoint),
                style: TextStyle(
                  fontSize: s.size,
                  fontFamily: s.icon!.fontFamily,
                  package: s.icon!.fontPackage,
                  color: symbolColor,
                ),
              )
            : TextSpan(
                text: s.text,
                style: TextStyle(
                  fontSize: s.size * 0.9,
                  fontWeight: FontWeight.w700,
                  color: symbolColor,
                ),
              ),
      )..layout();

      textPainter.paint(
        canvas,
        Offset(-textPainter.width / 2, -textPainter.height / 2),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SymbolsPainter oldDelegate) => true;
}