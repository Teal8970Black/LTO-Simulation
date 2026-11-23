import 'dart:math';
import 'package:flutter/material.dart';

class StopSignComponent {
  /// Returns true when the player is approaching the front face of the sign
  static bool isPointingAtPlayer({
    required double signX,
    required double signY,
    required double facingAngle,
    required double playerX,
    required double playerY,
  }) {
    final double toPlayerX = playerX - signX;
    final double toPlayerY = playerY - signY;
    return (toPlayerX * cos(facingAngle) + toPlayerY * sin(facingAngle)) > 0;
  }

  /// Draws a 2.5D projected LTO Red Octagonal STOP sign
  static void drawStopSign(
    Canvas canvas, {
    required double x,
    required double baseY,
    required double scale,
    bool isFacingPlayer = true,
  }) {
    final double poleHeight = 135.0 * scale;
    final double poleWidth = max(2.0, 4.5 * scale);
    final double signRadius = max(7.0, 22.0 * scale);
    final double signCenterY = baseY - poleHeight + signRadius * 0.6;

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, baseY),
        width: signRadius * 1.5,
        height: max(2.0, 5.0 * scale),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );

    // Steel post
    canvas.drawRect(
      Rect.fromLTWH(
        x - poleWidth / 2,
        signCenterY,
        poleWidth,
        baseY - signCenterY,
      ),
      Paint()..color = const Color(0xFF757575),
    );

    // Build octagon path
    final Path octagon = _buildOctagon(Offset(x, signCenterY), signRadius);

    if (isFacingPlayer) {
      // Red fill + white border
      canvas.drawPath(octagon, Paint()..color = const Color(0xFFD32F2F));
      canvas.drawPath(
        octagon,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.0, 2.2 * scale),
      );

      // "STOP" label when close enough to read
      if (scale > 0.28) {
        final textPainter = TextPainter(
          text: TextSpan(
            text: 'STOP',
            style: TextStyle(
              color: Colors.white,
              fontSize: max(6.0, 12.5 * scale),
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        textPainter.paint(
          canvas,
          Offset(
            x - textPainter.width / 2,
            signCenterY - textPainter.height / 2,
          ),
        );
      }
    } else {
      // Rear metallic view
      canvas.drawPath(octagon, Paint()..color = const Color(0xFF616161));
    }
  }

  static Path _buildOctagon(Offset center, double r) {
    final path = Path();
    for (int i = 0; i < 8; i++) {
      final double angle = (pi / 8) + (i * pi / 4);
      final double px = center.dx + r * cos(angle);
      final double py = center.dy + r * sin(angle);
      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }
    path.close();
    return path;
  }
}
