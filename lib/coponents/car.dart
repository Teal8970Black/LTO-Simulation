import 'dart:math';
import 'dart:ui' as ui;


import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/driving_game.dart';

class PlayerCar {
  // Position, orientation, and velocity
  double x = 0.0;
  double y = 0.0;
  double angle = 0.0;
  double speed = 0.0;

  // Vehicle physics constants
  static const double maxSpeed = 750.0;
  static const double offRoadMaxSpeed = 220.0;
  static const double maxReverseSpeed = -240.0;
  static const double accel = 420.0;
  static const double braking = 850.0;
  static const double friction = 240.0;
  static const double offRoadDrag = 600.0;
  static const double turnRate = 2.1;

  // Input flags
  bool _keyUp = false;
  bool _keyDown = false;
  bool _keyLeft = false;
  bool _keyRight = false;

  /// Current speed converted to a 0–120 KM/H scale for the speedometer
  int get displayKmh => ((speed.abs() / maxSpeed) * 120).round();

  
  int gear = 1; // 0 = Reverse (R), 1..6 = Forward Gears
  bool _nWasPressed = false;
  bool _mWasPressed = false;

  // Max speed (in KM/H) for each gear (index 0 = Reverse)
  static const List<int> gearMaxKmh = [
    20,  // Gear 0 (R - Reverse)
    20,  // Gear 1
    30,  // Gear 2
    40,  // Gear 3
    60,  // Gear 4
    80,  // Gear 5
    100, // Gear 6
  ];

  // Acceleration multiplier per gear
  static const List<double> gearAccelFactor = [
    0.75, // Gear 0 (R - Reverse)
    1.15, // Gear 1
    1.05, // Gear 2
    0.95, // Gear 3
    0.85, // Gear 4
    0.75, // Gear 5
    0.65, // Gear 6
  ];

  /// Current transmission gear label ('D', 'R', or 'N')
  String get currentGear => gear == 0 ? 'R' : '$gear';

  /// Handles both WASD and Arrow keys for driving
  bool handleKeyEvent(Set<LogicalKeyboardKey> keysPressed) {
    final bool nPressed = keysPressed.contains(LogicalKeyboardKey.keyN);
    final bool mPressed = keysPressed.contains(LogicalKeyboardKey.keyM);

    if (nPressed && !_nWasPressed) {
      gear = (gear - 1).clamp(0, 6);
    }
    if (mPressed && !_mWasPressed) {
      gear = (gear + 1).clamp(0, 6);
    }

    _nWasPressed = nPressed;
    _mWasPressed = mPressed;


    _keyUp =
        keysPressed.contains(LogicalKeyboardKey.keyW) ||
        keysPressed.contains(LogicalKeyboardKey.arrowUp);
    _keyDown =
        keysPressed.contains(LogicalKeyboardKey.keyS) ||
        keysPressed.contains(LogicalKeyboardKey.arrowDown);
    _keyLeft =
        keysPressed.contains(LogicalKeyboardKey.keyA) ||
        keysPressed.contains(LogicalKeyboardKey.arrowLeft);
    _keyRight =
        keysPressed.contains(LogicalKeyboardKey.keyD) ||
        keysPressed.contains(LogicalKeyboardKey.arrowRight);
    return true;
  }

  /// Helper to check if a tile is part of a drivable road
  bool _isRoadTile(TileType t) {
    return t == TileType.asphalt ||
        t == TileType.centerLineH ||
        t == TileType.centerLineV ||
        t == TileType.laneLineH ||
        t == TileType.laneLineV ||
        t == TileType.intersection ||
        t == TileType.crosswalkH ||
        t == TileType.crosswalkV;
  }

  /// Places the car onto the road nearest to the bottom-right corner of the map
  void spawnOnRoad({
    required List<List<TileType>> worldGrid,
    required int mapRows,
    required int mapCols,
    required double tileSize,
  }) {
    for (int r = mapRows - 1; r >= 0; r--) {
      for (int c = mapCols - 1; c >= 0; c--) {
        if (_isRoadTile(worldGrid[r][c])) {
          // Step 1 tile inward (up/left) from the outer curb so the car is centered in the lane
          final int spawnCol = max(0, c - 1);
          final int spawnRow = max(0, r - 1);

          x = spawnCol * tileSize + (tileSize / 2);
          y = spawnRow * tileSize + (tileSize / 2);

          // Automatically face along the road (north = -pi/2, west = pi)
          if (spawnRow - 3 >= 0 &&
              _isRoadTile(worldGrid[spawnRow - 3][spawnCol])) {
            angle = -pi / 2; // Facing North (up the vertical road)
          } else if (spawnCol - 3 >= 0 &&
              _isRoadTile(worldGrid[spawnRow][spawnCol - 3])) {
            angle = pi; // Facing West (left along the horizontal road)
          } else {
            angle = -pi / 2;
          }

          speed = 0.0;
          return;
        }
      }
    }
  }

  /// Updates acceleration, braking, steering, off-road drag, and building collisions
  void update(
    double dt, {
    required bool isOffRoad,
    required List<WorldProp> worldProps,
    required int mapCols,
    required int mapRows,
    required double tileSize,
  }) {
    // Convert the active gear's KM/H limit into internal speed units
    // Matches `int get displayKmh => ((speed.abs() / maxSpeed) * 120).round();`
    final double accelMult = gearAccelFactor[gear];
    final double gearCapSpeed = isOffRoad
        ? offRoadMaxSpeed
        : (gearMaxKmh[gear] / 120.0) * maxSpeed;

    // Dedicated Throttle (_keyUp) & Brake (_keyDown)
    if (_keyUp) {
      if (gear == 0) {
        // Reverse Gear (R): throttle accelerates backward up to Gear R cap
        if (speed > 0) {
          speed = max(0, speed - braking * dt);
        } else {
          final double targetRev = max(maxReverseSpeed, -gearCapSpeed);
          if (speed > targetRev) {
            speed = max(targetRev, speed - (accel * accelMult) * dt);
          } else {
            speed = min(targetRev, speed + (accel * 0.8) * dt);
          }
        }
      } else {
        // Forward Gears (1..6): throttle accelerates forward up to selected gear cap
        if (speed < 0) {
          speed = min(0, speed + braking * dt);
        } else if (speed < gearCapSpeed) {
          speed = min(gearCapSpeed, speed + (accel * accelMult) * dt);
        } else {
          // Smooth engine braking if downshifted from a higher speed
          speed = max(gearCapSpeed, speed - (accel * 0.8) * dt);
        }
      }
    } else if (_keyDown) {
      // Brake pedal slows the car down toward 0 from either direction
      if (speed > 0) {
        speed = max(0, speed - braking * dt);
      } else if (speed < 0) {
        speed = min(0, speed + braking * dt);
      }
    } else {
      // Natural coasting friction
      if (speed > 0) {
        speed = max(0, speed - friction * dt);
      } else if (speed < 0) {
        speed = min(0, speed + friction * dt);
      }
    }

    // Off-road drag when driving forward or backward on grass/sidewalk
    if (isOffRoad && speed.abs() > offRoadMaxSpeed) {
      speed = speed > 0
          ? max(offRoadMaxSpeed, speed - offRoadDrag * dt)
          : min(-offRoadMaxSpeed, speed + offRoadDrag * dt);
    }
    speed = speed.clamp(maxReverseSpeed, maxSpeed);

    // Steering (only turns when moving)
    if (speed.abs() > 5) {
      final double speedFactor = sqrt(speed.abs() / maxSpeed);
      final double reverseSign = speed >= 0 ? 1.0 : -1.0;
      if (_keyLeft) {
        angle -= turnRate * dt * speedFactor * reverseSign;
      }
      if (_keyRight) {
        angle += turnRate * dt * speedFactor * reverseSign;
      }
    }

    // Predict next position and check solid structure collisions
    final double nextX = x + cos(angle) * speed * dt;
    final double nextY = y + sin(angle) * speed * dt;

    bool hitBuilding = false;
    for (final prop in worldProps) {
      if (prop.kind != PropKind.trafficLight &&
          prop.kind != PropKind.stopSign &&
          prop.kind != PropKind.speedLimitSign &&
          prop.kind != PropKind.oneWaySign &&
          prop.kind != PropKind.noUTurnSign &&
          prop.kind != PropKind.schoolZoneSign &&
          prop.kind != PropKind.pedestrianCrossingSign &&
          prop.kind != PropKind.tree) {
        final double dx = nextX - prop.worldX;
        final double dy = nextY - prop.worldY;
        if (dx.abs() < prop.worldWidth * 0.35 &&
            dy.abs() < prop.worldWidth * 0.35) {
          hitBuilding = true;
          break;
        }
      }
    }

    if (hitBuilding) {
      speed = -speed * 0.35;
    } else {
      x = nextX.clamp(0, (mapCols - 1) * tileSize);
      y = nextY.clamp(0, (mapRows - 1) * tileSize);
    }
  }

    ui.Image? _carSprite;

  /// Pre-bakes a detailed 2.5D behind-the-car sprite for the player's vehicle
  Future<void> bakeCarSprite({
    Color bodyColor = const Color(0xFF0288D1), // LTO Driving School Blue
  }) async {
    const int imgW = 240;
    const int imgH = 150;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final double w = imgW.toDouble();
    final double h = imgH.toDouble();


    final Color darkShade = Color.lerp(bodyColor, Colors.black, 0.32)!;
    final Color midShade = Color.lerp(bodyColor, Colors.black, 0.14)!;
    final Color highlight = Color.lerp(bodyColor, Colors.white, 0.28)!;

    final Paint bodyPaint = Paint()..color = bodyColor;
    final Paint midPaint = Paint()..color = midShade;
    final Paint darkPaint = Paint()..color = darkShade;
    final Paint highlightPaint = Paint()..color = highlight;
    final Paint tirePaint = Paint()..color = const Color(0xFF141414);
    final Paint bumperPaint = Paint()..color = const Color(0xFF263238);
    final Paint glassPaint = Paint()..color = const Color(0xFF1C262B);

    // 1. Wide Rear Tires
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(20, h - 34, 34, 28),
        const Radius.circular(6),
      ),
      tirePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w - 54, h - 34, 34, 28),
        const Radius.circular(6),
      ),
      tirePaint,
    );

    // 2. Side Mirrors
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(16, 56, 22, 13),
        const Radius.circular(4),
      ),
      darkPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w - 38, 56, 22, 13),
        const Radius.circular(4),
      ),
      darkPaint,
    );

    // 3. Tapered Cabin & Roof (trapezoid silhouette for 2.5D perspective)
    final Path cabinPath = Path()
      ..moveTo(52, 22)
      ..lineTo(w - 52, 22)
      ..lineTo(w - 34, 66)
      ..lineTo(34, 66)
      ..close();
    canvas.drawPath(cabinPath, midPaint);

    // Roof highlight
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(56, 20, w - 112, 7),
        const Radius.circular(4),
      ),
      highlightPaint,
    );

    // 4. Tinted Rear Windshield + Reflection Streak
    final Path windowPath = Path()
      ..moveTo(58, 28)
      ..lineTo(w - 58, 28)
      ..lineTo(w - 43, 62)
      ..lineTo(43, 62)
      ..close();
    canvas.drawPath(windowPath, glassPaint);

    canvas.drawLine(
      const Offset(66, 32),
      const Offset(86, 58),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );

    // 5. Rear Trunk Spoiler
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(28, 60, w - 56, 8),
        const Radius.circular(3),
      ),
      darkPaint,
    );

    // 6. Main Rear Body / Trunk Deck
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(18, 65, w - 36, h - 83),
        const Radius.circular(14),
      ),
      bodyPaint,
    );

    // Trunk top edge highlight
    canvas.drawRect(
      Rect.fromLTWH(30, 67, w - 60, 4),
      highlightPaint,
    );

    // 7. License Plate Recess & Plate ("LTO 2026")
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.5, 96),
          width: 54,
          height: 22,
        ),
        const Radius.circular(4),
      ),
      darkPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.5, 96),
          width: 46,
          height: 16,
        ),
        const Radius.circular(2),
      ),
      Paint()..color = Colors.white,
    );

    // 8. Rear Bumper Diffuser & Dual Exhaust Tips
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(16, h - 24, w - 32, 16),
        const Radius.circular(6),
      ),
      bumperPaint,
    );
    final Paint exhaustPaint = Paint()..color = const Color(0xFF90A4AE);
    canvas.drawCircle(Offset(52, h - 14), 5.5, exhaustPaint);
    canvas.drawCircle(Offset(w - 52, h - 14), 5.5, exhaustPaint);

    // 9. Base Tail Light Housings (unlit dark red)
    final Paint housingPaint = Paint()..color = const Color(0xFF7F0000);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(26, 76, 42, 16),
        const Radius.circular(4),
      ),
      housingPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w - 68, 76, 42, 16),
        const Radius.circular(4),
      ),
      housingPaint,
    );

    final picture = recorder.endRecording();
    _carSprite = await picture.toImage(imgW, imgH);
  }


  /// Renders the behind-the-car view at the bottom center of the screen
  void render(
    Canvas canvas, {
    required double screenWidth,
    required double screenHeight,
    required bool isOffRoad,
  }) {
    final double centerX = screenWidth * 0.5;
    final double baseY = screenHeight - 28.0;
    const double drawW = 210.0;
    const double drawH = 132.0;

    // Subtle steering lean & off-road vibration
    final double steerLean =
        ((_keyRight ? 1.0 : 0.0) - (_keyLeft ? 1.0 : 0.0)) *
        (speed.abs() / maxSpeed) *
        0.045;
    final double bumpY =
        (isOffRoad && speed.abs() > 10) ? sin(x * 0.25 + y * 0.25) * 2.5 : 0.0;

    // Ground contact shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(centerX, baseY + 2),
        width: drawW * 0.96,
        height: 24,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.42),
    );

    canvas.save();
    canvas.translate(centerX, baseY + bumpY);
    canvas.rotate(steerLean);

    if (_carSprite != null) {
      final Rect dstRect = Rect.fromLTWH(
        -drawW * 0.5,
        -drawH,
        drawW,
        drawH,
      );
      final Rect srcRect = Rect.fromLTWH(
        0,
        0,
        _carSprite!.width.toDouble(),
        _carSprite!.height.toDouble(),
      );
      canvas.drawImageRect(_carSprite!, srcRect, dstRect, Paint());

      // Dynamic Brake Lights (bright red glow when holding Down/Brake)
      final bool isBraking = _keyDown;
      final Paint tailGlow = Paint()
        ..color = isBraking
            ? const Color(0xFFFF1744)
            : const Color(0xFFD50000).withValues(alpha: 0.85);

      const double sx = drawW / 240.0;
      const double sy = drawH / 150.0;
      final double lightY = -drawH + 76 * sy;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-drawW * 0.5 + 28 * sx, lightY, 38 * sx, 14 * sy),
          const Radius.circular(3),
        ),
        tailGlow,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(drawW * 0.5 - 66 * sx, lightY, 38 * sx, 14 * sy),
          const Radius.circular(3),
        ),
        tailGlow,
      );

      // White Reverse Backup Lights when shifted into Gear R (gear == 0)
      if (gear == 0) {
        final Paint revPaint = Paint()..color = const Color(0xFFFFFDE7);
        canvas.drawRect(
          Rect.fromLTWH(-drawW * 0.5 + 54 * sx, lightY + 3 * sy, 10 * sx, 8 * sy),
          revPaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(drawW * 0.5 - 64 * sx, lightY + 3 * sy, 10 * sx, 8 * sy),
          revPaint,
        );
      }
    }

    canvas.restore();
  }
}