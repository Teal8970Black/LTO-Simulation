import 'dart:math';
import 'package:flutter/material.dart';

class SpeedLimitSignComponent {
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

  /// Draws a 2.5D projected LTO Speed Limit sign (e.g. 30, 40, 60 KM/H)
  static void drawSpeedLimitSign(
    Canvas canvas, {
    required double x,
    required double baseY,
    required double scale,
    int limitKmh = 40,
    bool isFacingPlayer = true,
  }) {
    final double poleHeight = 135.0 * scale;
    final double poleWidth = max(2.0, 4.5 * scale);
    final double radius = max(7.0, 21.0 * scale);
    final double centerY = baseY - poleHeight + radius * 0.6;
    final Offset center = Offset(x, centerY);

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, baseY),
        width: radius * 1.5,
        height: max(2.0, 5.0 * scale),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );

    // Steel post
    canvas.drawRect(
      Rect.fromLTWH(x - poleWidth / 2, centerY, poleWidth, baseY - centerY),
      Paint()..color = const Color(0xFF757575),
    );

    if (isFacingPlayer) {
      // White sign face with bold red LTO regulatory ring
      canvas.drawCircle(center, radius, Paint()..color = Colors.white);
      canvas.drawCircle(
        center,
        radius * 0.88,
        Paint()
          ..color = const Color(0xFFD32F2F)
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.5, 4.2 * scale),
      );

      if (scale > 0.25) {
        final textPainter = TextPainter(
          text: TextSpan(
            text: '$limitKmh',
            style: TextStyle(
              color: Colors.black,
              fontSize: max(7.0, 15.0 * scale),
              fontWeight: FontWeight.w900,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        textPainter.paint(
          canvas,
          Offset(x - textPainter.width / 2, centerY - textPainter.height / 2),
        );
      }
    } else {
      // Rear metallic view
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = const Color(0xFF616161),
      );
    }
  }
}
