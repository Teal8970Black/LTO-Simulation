import 'dart:math';
import 'package:flutter/material.dart';

class OneWaySignComponent {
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

  /// Draws a 2.5D projected ONE WAY sign with a left or right arrow
  static void drawOneWaySign(
    Canvas canvas, {
    required double x,
    required double baseY,
    required double scale,
    bool pointsRight = true,
    bool isFacingPlayer = true,
  }) {
    final double poleHeight = 135.0 * scale;
    final double poleWidth = max(2.0, 4.5 * scale);
    final double boardW = max(16.0, 52.0 * scale);
    final double boardH = max(7.0, 20.0 * scale);
    final double centerY = baseY - poleHeight + boardH * 0.5;

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, baseY),
        width: boardW * 0.8,
        height: max(2.0, 5.0 * scale),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );

    // Steel post
    canvas.drawRect(
      Rect.fromLTWH(x - poleWidth / 2, centerY, poleWidth, baseY - centerY),
      Paint()..color = const Color(0xFF757575),
    );

    final boardRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(x, centerY),
        width: boardW,
        height: boardH,
      ),
      Radius.circular(max(1.0, 2.5 * scale)),
    );

    if (isFacingPlayer) {
      // Black/Navy rectangular plate with white border
      canvas.drawRRect(boardRect, Paint()..color = const Color(0xFF1A237E));
      canvas.drawRRect(
        boardRect,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(0.8, 1.5 * scale),
      );

      // White directional arrow
      final double dir = pointsRight ? 1.0 : -1.0;
      final double arrowHalfW = boardW * 0.36;
      final double shaftH = boardH * 0.16;
      final double headW = boardW * 0.18;
      final double headH = boardH * 0.34;

      final arrowPath = Path()
        ..moveTo(x - dir * arrowHalfW, centerY - shaftH)
        ..lineTo(x + dir * (arrowHalfW - headW), centerY - shaftH)
        ..lineTo(x + dir * (arrowHalfW - headW), centerY - headH)
        ..lineTo(x + dir * arrowHalfW, centerY)
        ..lineTo(x + dir * (arrowHalfW - headW), centerY + headH)
        ..lineTo(x + dir * (arrowHalfW - headW), centerY + shaftH)
        ..lineTo(x - dir * arrowHalfW, centerY + shaftH)
        ..close();

      canvas.drawPath(arrowPath, Paint()..color = Colors.white);
    } else {
      canvas.drawRRect(boardRect, Paint()..color = const Color(0xFF616161));
    }
  }
}
