import 'dart:math';
import 'package:flutter/material.dart';

class PedestrianCrossingSignComponent {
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

  /// Draws a 2.5D projected LTO Yellow Diamond PEDESTRIAN CROSSING sign
  static void drawPedestrianCrossingSign(
    Canvas canvas, {
    required double x,
    required double baseY,
    required double scale,
    bool isFacingPlayer = true,
  }) {
    final double poleHeight = 135.0 * scale;
    final double poleWidth = max(2.0, 4.5 * scale);
    final double radius = max(8.0, 23.0 * scale);
    final double centerY = baseY - poleHeight + radius * 0.65;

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

    // Diamond path
    final Path diamond = Path()
      ..moveTo(x, centerY - radius)
      ..lineTo(x + radius, centerY)
      ..lineTo(x, centerY + radius)
      ..lineTo(x - radius, centerY)
      ..close();

    if (isFacingPlayer) {
      // LTO Warning Yellow fill + black border
      canvas.drawPath(diamond, Paint()..color = const Color(0xFFFFD600));
      canvas.drawPath(
        diamond,
        Paint()
          ..color = Colors.black
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.0, 2.2 * scale),
      );

      // Pedestrian silhouette + zebra crosswalk dashes
      if (scale > 0.2) {
        final figPaint = Paint()..color = Colors.black;
        final strokePaint = Paint()
          ..color = Colors.black
          ..strokeWidth = max(1.3, 2.6 * scale)
          ..strokeCap = StrokeCap.round;

        // Head & torso
        final double headY = centerY - radius * 0.34;
        canvas.drawCircle(Offset(x, headY), radius * 0.11, figPaint);
        canvas.drawLine(
          Offset(x, headY + radius * 0.11),
          Offset(x, centerY + radius * 0.10),
          strokePaint,
        );

        // Striding legs
        canvas.drawLine(
          Offset(x, centerY + radius * 0.10),
          Offset(x - radius * 0.18, centerY + radius * 0.36),
          strokePaint,
        );
        canvas.drawLine(
          Offset(x, centerY + radius * 0.10),
          Offset(x + radius * 0.18, centerY + radius * 0.36),
          strokePaint,
        );

        // Swinging arms
        canvas.drawLine(
          Offset(x, headY + radius * 0.20),
          Offset(x - radius * 0.16, centerY + radius * 0.04),
          strokePaint,
        );
        canvas.drawLine(
          Offset(x, headY + radius * 0.20),
          Offset(x + radius * 0.16, centerY + radius * 0.02),
          strokePaint,
        );

        // Crosswalk dashes underneath feet
        final double stripeY = centerY + radius * 0.44;
        for (int i = -1; i <= 1; i++) {
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(x + i * radius * 0.22, stripeY),
              width: radius * 0.13,
              height: max(1.2, 2.2 * scale),
            ),
            figPaint,
          );
        }
      }
    } else {
      // Rear metallic view
      canvas.drawPath(diamond, Paint()..color = const Color(0xFF616161));
    }
  }
}
