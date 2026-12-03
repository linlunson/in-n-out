import 'package:material_ui/material_ui.dart';

/// Tailscale's nine-dot mark, drawn in one colour at any size.
class TailscaleGlyph extends StatelessWidget {
  const TailscaleGlyph({super.key, required this.size, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _NineDotsPainter(
        color: color ?? IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}

class TailscaleGlyphIcon extends StatelessWidget {
  const TailscaleGlyphIcon({super.key, required this.size, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return TailscaleGlyph(size: size, color: color);
  }
}

class _NineDotsPainter extends CustomPainter {
  const _NineDotsPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final radius = size.width * 0.11;
    final step = size.width * 0.26;
    final center = size.width / 2;
    for (var row = -1; row <= 1; row++) {
      for (var col = -1; col <= 1; col++) {
        canvas.drawCircle(
          Offset(center + col * step, center + row * step),
          radius,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_NineDotsPainter oldDelegate) =>
      oldDelegate.color != color;
}
