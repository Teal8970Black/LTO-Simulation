import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../game/driving_game.dart';
import 'traffic_light.dart';

enum VehicleBodyType { sedan, jeepney }

enum VehicleViewAngle { rear, front, side }

class NpcVehicle {
  // Logical road-center anchor used for tile & intersection navigation
  double gridX;
  double gridY;

  // Actual world position shifted to the right-hand lane (used for rendering & collisions)
  double worldX;
  double worldY;

  double angle; // Radians: 0 = East, pi/2 = South, pi = West, -pi/2 = North
  double speed;
  final int colorIndex;
  final VehicleBodyType bodyType;
  double turnCooldown = 0.0;

  NpcVehicle({
    required this.gridX,
    required this.gridY,
    required this.worldX,
    required this.worldY,
    required this.angle,
    required this.speed,
    required this.colorIndex,
    this.bodyType = VehicleBodyType.sedan,
  });
}

class NpcTrafficManager {
  final List<NpcVehicle> vehicles = [];
  final Random _rand = Random();

  /// Pre-baked 2.5D vehicle sprites keyed by "colorIndex_bodyType_view"
  final Map<String, ui.Image> _vehicleSprites = {};

  /// Right-hand lane shift in world units (keeps oncoming cars separated on 64px+ roads)
  static const double rightLaneOffset = 22.0;

  static const List<Color> _carColors = [
    Color(0xFFD32F2F), // Red Sedan
    Color(0xFF1976D2), // Blue Hatchback
    Color(0xFFFBC02D), // Yellow Taxi / Jeepney
    Color(0xFF388E3C), // Green SUV
    Color(0xFF7B1FA2), // Purple Sedan
    Color(0xFFF57C00), // Orange Van
    Color(0xFFECEFF1), // White Sedan
  ];

  /// Pre-bakes front, rear, and side sprites for all vehicle colors & types
  Future<void> bakeVehicleSprites() async {
    _vehicleSprites.clear();
    for (int c = 0; c < _carColors.length; c++) {
      for (final type in VehicleBodyType.values) {
        for (final view in VehicleViewAngle.values) {
          final String key = '${c}_${type.index}_${view.index}';
          _vehicleSprites[key] = await _renderSpriteToImage(
            baseColor: _carColors[c],
            type: type,
            view: view,
          );
        }
      }
    }
  }

  Future<ui.Image> _renderSpriteToImage({
    required Color baseColor,
    required VehicleBodyType type,
    required VehicleViewAngle view,
  }) async {
    final bool isSide = view == VehicleViewAngle.side;
    final bool isJeepney = type == VehicleBodyType.jeepney;

    final int imgW = isSide ? (isJeepney ? 170 : 140) : (isJeepney ? 104 : 96);
    final int imgH = isJeepney ? 92 : 76;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final double w = imgW.toDouble();
    final double h = imgH.toDouble();

    final Color darkShade = Color.lerp(baseColor, Colors.black, 0.28)!;
    final Color lightHighlight = Color.lerp(baseColor, Colors.white, 0.25)!;
    final Paint bodyPaint = Paint()..color = baseColor;
    final Paint shadePaint = Paint()..color = darkShade;
    final Paint highlightPaint = Paint()..color = lightHighlight;
    final Paint glassPaint = Paint()..color = const Color(0xFF263238);
    final Paint glassReflect = Paint()
      ..color = Colors.white.withValues(alpha: 0.22);
    final Paint tirePaint = Paint()..color = const Color(0xFF151515);
    final Paint rimPaint = Paint()..color = const Color(0xFFB0BEC5);
    final Paint bumperPaint = Paint()..color = const Color(0xFF37474F);

  
    if (isSide) {
      // ==================== SIDE PROFILE SPRITE ====================
      final double wheelR = isJeepney ? 12.0 : 11.0;
      final double chassisBottom = h - wheelR * 0.85;
      final double chassisTop = isJeepney ? h * 0.44 : h * 0.48;
      final double roofTop = isJeepney ? h * 0.14 : h * 0.20;

      // Lower body
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(6, chassisTop, w - 6, chassisBottom),
          const Radius.circular(8),
        ),
        bodyPaint,
      );

      // Hood / trunk highlight stripe
      canvas.drawRect(
        Rect.fromLTWH(10, chassisTop + 3, w - 20, 4),
        highlightPaint,
      );

      // Cabin / Roof
      final double cabinLeft = isJeepney ? 26.0 : w * 0.22;
      final double cabinRight = isJeepney ? w - 10.0 : w * 0.80;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(cabinLeft, roofTop, cabinRight, chassisTop + 4),
          const Radius.circular(7),
        ),
        bodyPaint,
      );

      // Windows (Jeepney has open passenger windows + stainless roof rack)
      if (isJeepney) {
        // Front cab window
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              cabinLeft + 4,
              roofTop + 5,
              cabinLeft + 24,
              chassisTop,
            ),
            const Radius.circular(3),
          ),
          glassPaint,
        );
        // Open rear passenger bay cutouts
        for (double wx = cabinLeft + 32; wx < cabinRight - 18; wx += 22) {
          canvas.drawRect(
            Rect.fromLTWH(wx, roofTop + 6, 16, chassisTop - roofTop - 7),
            glassPaint,
          );
        }
        // Decorative Philippine Jeepney chrome/red stripe
        canvas.drawRect(
          Rect.fromLTWH(14, chassisTop + 10, w - 28, 5),
          Paint()..color = const Color(0xFFD32F2F),
        );
      } else {
        // Sedan front & rear side windows
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              cabinLeft + 5,
              roofTop + 5,
              cabinRight - 5,
              chassisTop,
            ),
            const Radius.circular(4),
          ),
          glassPaint,
        );
        // B-pillar divider
        canvas.drawRect(
          Rect.fromLTWH(
            (cabinLeft + cabinRight) * 0.5 - 2,
            roofTop + 4,
            4,
            chassisTop - roofTop - 4,
          ),
          bodyPaint,
        );
      }

      // Front & rear bumpers
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(3, chassisBottom - 9, 10, 8),
          const Radius.circular(3),
        ),
        bumperPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w - 13, chassisBottom - 9, 10, 8),
          const Radius.circular(3),
        ),
        bumperPaint,
      );

      // Headlight (left) & Taillight (right)
      canvas.drawRect(
        Rect.fromLTWH(5, chassisTop + 5, 5, 7),
        Paint()..color = const Color(0xFFFFF59D),
      );
      canvas.drawRect(
        Rect.fromLTWH(w - 10, chassisTop + 5, 5, 7),
        Paint()..color = const Color(0xFFE53935),
      );

      // Wheels + rims
      final double frontWheelX = w * 0.23;
      final double rearWheelX = w * 0.77;
      for (final wx in [frontWheelX, rearWheelX]) {
        canvas.drawCircle(Offset(wx, chassisBottom), wheelR, tirePaint);
        canvas.drawCircle(Offset(wx, chassisBottom), wheelR * 0.52, rimPaint);
      }
    } else {
      // ==================== FRONT / REAR 2.5D SPRITE ====================
      final bool isFront = view == VehicleViewAngle.front;
      final double tireW = 14.0;
      final double tireH = 12.0;
      final double bodyBottom = h - 7.0;
      final double bodyTop = isJeepney ? h * 0.40 : h * 0.46;
      final double roofTop = isJeepney ? h * 0.12 : h * 0.18;

      // Tires tucked under fenders
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(10, bodyBottom - tireH + 4, tireW, tireH),
          const Radius.circular(3),
        ),
        tirePaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w - 10 - tireW, bodyBottom - tireH + 4, tireW, tireH),
          const Radius.circular(3),
        ),
        tirePaint,
      );

      // Side mirrors
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(4, bodyTop - 2, 9, 7),
          const Radius.circular(2),
        ),
        shadePaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w - 13, bodyTop - 2, 9, 7),
          const Radius.circular(2),
        ),
        shadePaint,
      );

      // Upper cabin / roof
      final double roofInset = isJeepney ? 15.0 : 18.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(roofInset, roofTop, w - roofInset, bodyTop + 6),
          const Radius.circular(8),
        ),
        bodyPaint,
      );

      // Windshield / Rear Window
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            roofInset + 5,
            roofTop + 5,
            w - roofInset - 5,
            bodyTop + 1,
          ),
          const Radius.circular(5),
        ),
        glassPaint,
      );
      // Diagonal windshield reflection streak
      canvas.drawLine(
        Offset(roofInset + 10, roofTop + 8),
        Offset(roofInset + 20, bodyTop - 2),
        glassReflect..strokeWidth = 3,
      );

      // Jeepney route signboard on top of windshield
      if (isJeepney) {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(w * 0.5, roofTop + 3),
            width: 34,
            height: 6,
          ),
          Paint()..color = const Color(0xFFFFEB3B),
        );
      }

      // Main lower body / trunk / hood
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(9, bodyTop, w - 9, bodyBottom),
          const Radius.circular(7),
        ),
        bodyPaint,
      );

      // Subtle hood/trunk contour line
      canvas.drawRect(
        Rect.fromLTRB(14, bodyTop + 2, w - 14, bodyTop + 5),
        highlightPaint,
      );

      // Grille (front) or License Plate recess (rear)
      if (isFront) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(w * 0.5, bodyTop + (bodyBottom - bodyTop) * 0.52),
              width: w * 0.34,
              height: 10,
            ),
            const Radius.circular(3),
          ),
          Paint()..color = const Color(0xFF212121),
        );
      } else {
        // Rear license plate
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(w * 0.5, bodyTop + (bodyBottom - bodyTop) * 0.55),
            width: 20,
            height: 8,
          ),
          Paint()..color = Colors.white,
        );
      }
      // Bumper
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(8, bodyBottom - 7, w - 8, bodyBottom),
          const Radius.circular(3),
        ),
        bumperPaint,
      );
      // Headlights (front) or Taillights (rear)
      final Paint lampPaint = Paint()
        ..color = isFront ? const Color(0xFFFFF9C4) : const Color(0xFFD50000);
      final double lampY = bodyTop + (bodyBottom - bodyTop) * 0.36;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(13, lampY, 14, 7),
          const Radius.circular(2),
        ),
        lampPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w - 27, lampY, 14, 7),
          const Radius.circular(2),
        ),
        lampPaint,
      );
    }
    final picture = recorder.endRecording();
    return picture.toImage(imgW, imgH);
  }

  /// Computes the right-hand lane world coordinates from a road-center anchor
  Offset _applyRightLaneOffset(double cx, double cy, double heading) {
    final double rightAngle = heading + pi / 2;
    return Offset(
      cx + cos(rightAngle) * rightLaneOffset,
      cy + sin(rightAngle) * rightLaneOffset,
    );
  }

  /// Spawns AI vehicles in right-hand lanes away from the player's starting spot
  void spawnTraffic({
    required List<List> worldGrid,
    required int mapRows,
    required int mapCols,
    required double tileSize,
    required double playerX,
    required double playerY,
    int count = 35,
  }) {
    vehicles.clear();
    final List validRoadSpawns = [];
    for (int r = 2; r < mapRows - 2; r++) {
      for (int c = 2; c < mapCols - 2; c++) {
        final TileType t = worldGrid[r][c];
        if (_isDrivableRoad(t)) {
          final double wx = c * tileSize + tileSize * 0.5;
          final double wy = r * tileSize + tileSize * 0.5;
          if (hypot(wx - playerX, wy - playerY) > 450) {
            validRoadSpawns.add(Offset(wx, wy));
          }
        }
      }
    }
    if (validRoadSpawns.isEmpty) return;
    validRoadSpawns.shuffle(_rand);
    for (final spawn in validRoadSpawns) {
      if (vehicles.length >= count) break;
      final bool tooClose = vehicles.any(
        (v) => hypot(v.gridX - spawn.dx, v.gridY - spawn.dy) < 220,
      );
      if (tooClose) continue;
      final double initialAngle = _pickValidRoadDirection(
        spawn.dx,
        spawn.dy,
        worldGrid: worldGrid,
        mapRows: mapRows,
        mapCols: mapCols,
        tileSize: tileSize,
      );
      final Offset lanePos = _applyRightLaneOffset(
        spawn.dx,
        spawn.dy,
        initialAngle,
      );
      vehicles.add(
        NpcVehicle(
          gridX: spawn.dx,
          gridY: spawn.dy,
          worldX: lanePos.dx,
          worldY: lanePos.dy,
          angle: initialAngle,
          speed: 140.0,
          colorIndex: _rand.nextInt(_carColors.length),
          bodyType: _rand.nextInt(4) == 0
              ? VehicleBodyType.jeepney
              : VehicleBodyType.sedan,
        ),
      );
    }
  }

  bool _isDrivableRoad(TileType t) {
    return t == TileType.asphalt ||
        t == TileType.centerLineH ||
        t == TileType.centerLineV ||
        t == TileType.laneLineH ||
        t == TileType.laneLineV ||
        t == TileType.intersection ||
        t == TileType.crosswalkH ||
        t == TileType.crosswalkV;
  }

  double _pickValidRoadDirection(
    double wx,
    double wy, {
    required List<List> worldGrid,
    required int mapRows,
    required int mapCols,
    required double tileSize,
    double? excludeOppositeOf,
  }) {
    const List dirs = [0.0, pi / 2, pi, -pi / 2];
    final List valid = [];
    for (final d in dirs) {
      if (excludeOppositeOf != null) {
        final double dot =
            cos(d) * cos(excludeOppositeOf) + sin(d) * sin(excludeOppositeOf);
        if (dot < -0.8) continue;
      }
      final double checkX = wx + cos(d) * tileSize * 1.1;
      final double checkY = wy + sin(d) * tileSize * 1.1;
      final int col = (checkX / tileSize).floor();
      final int row = (checkY / tileSize).floor();
      if (row >= 0 && row < mapRows && col >= 0 && col < mapCols) {
        if (_isDrivableRoad(worldGrid[row][col])) {
          valid.add(d);
        }
      }
    }
    if (valid.isEmpty) return excludeOppositeOf ?? 0.0;
    return valid[_rand.nextInt(valid.length)];
  }

  void update(
    double dt, {
    required List<List> worldGrid,
    required int mapRows,
    required int mapCols,
    required double tileSize,
    required TileType Function(double wx, double wy) getTileAtWorld,
    required List worldProps,
    required Map<String, Rect> scenarioZones,
    required double signalTimer,
    required double playerX,
    required double playerY,
  }) {
    for (final v in vehicles) {
      if (v.turnCooldown > 0) v.turnCooldown -= dt;
      // 1. Determine local zone speed limit
      double targetMaxSpeed = 165.0; // ~50 KM/H default city road pace
      final Offset pos = Offset(v.worldX, v.worldY);
      for (final entry in scenarioZones.entries) {
        if (entry.value.contains(pos)) {
          if (entry.key == 'zone_expressway') targetMaxSpeed = 300.0;
          if (entry.key == 'zone_multilane') targetMaxSpeed = 240.0;
          if (entry.key == 'zone_rotunda') targetMaxSpeed = 105.0;
          if (entry.key == 'zone_school_pedestrian') targetMaxSpeed = 75.0;
          break;
        }
      }
      bool mustStop = false;
      // 2. Stop for Red/Yellow Traffic Lights facing this vehicle
      for (final prop in worldProps) {
        if (prop.kind != PropKind.trafficLight) continue;
        final double dx = prop.worldX - v.worldX;
        final double dy = prop.worldY - v.worldY;
        final double dist = sqrt(dx * dx + dy * dy);
        if (dist > 170) continue;
        final double forwardDot =
            (dx * cos(v.angle) + dy * sin(v.angle)) / max(1.0, dist);
        final bool lightFacingCar = TrafficLightSystem.isPointingAtPlayer(
          lightX: prop.worldX,
          lightY: prop.worldY,
          facingAngle: prop.facingAngle,
          playerX: v.worldX,
          playerY: v.worldY,
        );
        if (forwardDot > 0.72 && lightFacingCar && dist < 140) {
          final LightColor signal = TrafficLightSystem.getActiveSignal(
            signalTimer,
            isHorizontalRoad: prop.isHorizontalRoad,
          );
          if (signal == LightColor.red || signal == LightColor.yellow) {
            mustStop = true;
            break;
          }
        }
      }
      // 3. Brake if the PlayerCar is directly ahead in the same lane
      if (!mustStop) {
        final double toPlayerX = playerX - v.worldX;
        final double toPlayerY = playerY - v.worldY;
        final double playerDist = sqrt(
          toPlayerX * toPlayerX + toPlayerY * toPlayerY,
        );
        if (playerDist < 135) {
          final double dot =
              (toPlayerX * cos(v.angle) + toPlayerY * sin(v.angle)) /
              max(1.0, playerDist);
          if (dot > 0.88) mustStop = true;
        }
      }
      // 4. Brake for another NpcVehicle ahead in the SAME lane/direction
      if (!mustStop) {
        for (final other in vehicles) {
          if (identical(other, v)) continue;
          final double dx = other.worldX - v.worldX;
          final double dy = other.worldY - v.worldY;
          final double d = sqrt(dx * dx + dy * dy);
          if (d < 130) {
            final double forwardDot =
                (dx * cos(v.angle) + dy * sin(v.angle)) / max(1.0, d);
            final double sameDirDot =
                cos(v.angle) * cos(other.angle) +
                sin(v.angle) * sin(other.angle);
            if (forwardDot > 0.90 && sameDirDot > 0.5) {
              mustStop = true;
              break;
            }
          }
        }
      }
      // 5. Smooth acceleration or braking
      if (mustStop) {
        v.speed = max(0.0, v.speed - 360.0 * dt);
      } else if (v.speed < targetMaxSpeed) {
        v.speed = min(targetMaxSpeed, v.speed + 180.0 * dt);
      } else {
        v.speed = max(targetMaxSpeed, v.speed - 200.0 * dt);
      }
      // 6. Navigate along the logical road-center grid
      final double lookAheadX = v.gridX + cos(v.angle) * (tileSize * 0.85);
      final double lookAheadY = v.gridY + sin(v.angle) * (tileSize * 0.85);
      final TileType aheadTile = getTileAtWorld(lookAheadX, lookAheadY);
      final TileType currentTile = getTileAtWorld(v.gridX, v.gridY);
      if (!_isDrivableRoad(aheadTile)) {
        v.angle = _pickValidRoadDirection(
          v.gridX,
          v.gridY,
          worldGrid: worldGrid,
          mapRows: mapRows,
          mapCols: mapCols,
          tileSize: tileSize,
          excludeOppositeOf: v.angle,
        );
        v.turnCooldown = 1.2;
      } else if (currentTile == TileType.intersection &&
          v.turnCooldown <= 0 &&
          _rand.nextDouble() < 0.04) {
        v.angle = _pickValidRoadDirection(
          v.gridX,
          v.gridY,
          worldGrid: worldGrid,
          mapRows: mapRows,
          mapCols: mapCols,
          tileSize: tileSize,
          excludeOppositeOf: v.angle,
        );
        v.turnCooldown = 2.0;
      }
      // 7. Advance logical grid position, then project onto the right-hand lane
      v.gridX = (v.gridX + cos(v.angle) * v.speed * dt).clamp(
        tileSize,
        (mapCols - 2) * tileSize,
      );
      v.gridY = (v.gridY + sin(v.angle) * v.speed * dt).clamp(
        tileSize,
        (mapRows - 2) * tileSize,
      );
      final Offset targetLanePos = _applyRightLaneOffset(
        v.gridX,
        v.gridY,
        v.angle,
      );
      final double lerpFactor = min(1.0, 8.0 * dt);
      v.worldX += (targetLanePos.dx - v.worldX) * lerpFactor;
      v.worldY += (targetLanePos.dy - v.worldY) * lerpFactor;
    }
  }

  /// Renders the pre-baked 2.5D vehicle sprite with dynamic brake-light glow
  void drawSingleVehicle(
    Canvas canvas, {
    required NpcVehicle vehicle,
    required double x,
    required double baseY,
    required double scale,
    required double playerAngle,
    
  }) {
    double relAngle = (vehicle.angle - playerAngle) % (2 * pi);
    if (relAngle > pi) relAngle -= 2 * pi;
    if (relAngle < -pi) relAngle += 2 * pi;
    final bool isSideView = relAngle.abs() > 0.65 && relAngle.abs() < 2.45;
    final bool isFacingPlayer = relAngle.abs() >= 2.45;
    final VehicleViewAngle view = isSideView
        ? VehicleViewAngle.side
        : (isFacingPlayer ? VehicleViewAngle.front : VehicleViewAngle.rear);
        final String key = '${vehicle.colorIndex}_${vehicle.bodyType.index}_${view.index}';

    final ui.Image? sprite = _vehicleSprites[key];
    final double baseW = isSideView
        ? (vehicle.bodyType == VehicleBodyType.jeepney ? 150.0 : 122.0)
        : (vehicle.bodyType == VehicleBodyType.jeepney ? 88.0 : 80.0);
    final double baseH = vehicle.bodyType == VehicleBodyType.jeepney
        ? 78.0
        : 64.0;
    final double drawW = max(16.0, baseW * scale);
    final double drawH = max(12.0, baseH * scale);
    // Ground contact shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, baseY),
        width: drawW * 1.05,
        height: max(3.0, 12.0 * scale),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );
    if (sprite != null) {
      final Rect dstRect = Rect.fromLTWH(
        x - drawW * 0.5,
        baseY - drawH,
        drawW,
        drawH,
      );
      final Rect srcRect = Rect.fromLTWH(
        0,
        0,
        sprite.width.toDouble(),
        sprite.height.toDouble(),
      );
      // Flip side sprite horizontally when the car is moving left-to-right across screen
      if (isSideView && relAngle > 0) {
        canvas.save();
        canvas.translate(x, 0);
        canvas.scale(-1, 1);
        canvas.translate(-x, 0);
        canvas.drawImageRect(sprite, srcRect, dstRect, Paint());
        canvas.restore();
      } else {
        canvas.drawImageRect(sprite, srcRect, dstRect, Paint());
      }
      // Bright red brake light glow overlay when stopped in rear view
      if (view == VehicleViewAngle.rear && vehicle.speed < 15) {
        final Paint brakeGlow = Paint()
          ..color = const Color(0xFFFF1744).withValues(alpha: 0.85);
        final double glowY = baseY - drawH * 0.34;
        canvas.drawCircle(
          Offset(x - drawW * 0.28, glowY),
          max(2.0, 5.0 * scale),
          brakeGlow,
        );
        canvas.drawCircle(
          Offset(x + drawW * 0.28, glowY),
          max(2.0, 5.0 * scale),
          brakeGlow,
        );
      }
    }
  }
}
double hypot(double dx, double dy) => sqrt(dx * dx + dy * dy);

