import 'dart:math';

import 'package:flutter/material.dart';

import '../game/driving_game.dart';
import 'traffic_light.dart';
import 'scoring_system.dart';

class NpcVehicle {
  // Logical road-center anchor used for tile & intersection navigation
  double gridX;
  double gridY;

  // Actual world position shifted to the right-hand lane (used for rendering & collisions)
  double worldX;
  double worldY;

  double angle; // Radians: 0 = East, pi/2 = South, pi = West, -pi/2 = North
  double speed;
  final Color bodyColor;
  final bool isJeepneyOrBus;
  double turnCooldown = 0.0;

  NpcVehicle({
    required this.gridX,
    required this.gridY,
    required this.worldX,
    required this.worldY,
    required this.angle,
    required this.speed,
    required this.bodyColor,
    this.isJeepneyOrBus = false,
  });
}

class NpcTrafficManager {
  final List<NpcVehicle> vehicles = [];
  final Random _rand = Random();

  /// Right-hand lane shift in world units (keeps oncoming cars separated on 64px+ roads)
  static const double rightLaneOffset = 22.0;

  static const List<Color> _carColors = [
    Color(0xFFE53935), // Red Sedan
    Color(0xFF1E88E5), // Blue Hatchback
    Color(0xFFFDD835), // Yellow Taxi / Jeepney
    Color(0xFF43A047), // Green SUV
    Color(0xFF8E24AA), // Purple Sedan
    Color(0xFFFB8C00), // Orange Van
    Color(0xFFECEFF1), // White Sedan
  ];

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
    required List<List<TileType>> worldGrid,
    required int mapRows,
    required int mapCols,
    required double tileSize,
    required double playerX,
    required double playerY,
    int count = 18,
  }) {
    
    vehicles.clear();
    final List<Offset> validRoadSpawns = [];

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
        (v) => hypot(v.gridX - spawn.dx, v.gridY - spawn.dy) < 160,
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
          bodyColor: _carColors[_rand.nextInt(_carColors.length)],
          isJeepneyOrBus: _rand.nextInt(4) == 0,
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

  /// Finds a cardinal direction (N, S, E, W) that continues onto a road tile
  double _pickValidRoadDirection(
    double wx,
    double wy, {
    required List<List<TileType>> worldGrid,
    required int mapRows,
    required int mapCols,
    required double tileSize,
    double? excludeOppositeOf,
  }) {
    const List<double> dirs = [0.0, pi / 2, pi, -pi / 2];
    final List<double> valid = [];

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

  /// Updates every AI vehicle's speed, traffic light stops, lane spacing & turns
  void update(
    double dt, {
    required List<List<TileType>> worldGrid,
    required int mapRows,
    required int mapCols,
    required double tileSize,
    required TileType Function(double wx, double wy) getTileAtWorld,
    required List<WorldProp> worldProps,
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
      // Smoothly interpolate into the new right-hand lane after turning corners
      final double lerpFactor = min(1.0, 8.0 * dt);
      v.worldX += (targetLanePos.dx - v.worldX) * lerpFactor;
      v.worldY += (targetLanePos.dy - v.worldY) * lerpFactor;
    }
  }

  /// Renders a 2.5D projected AI vehicle with orientation-aware silhouette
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
    final double baseW = isSideView
        ? (vehicle.isJeepneyOrBus ? 145.0 : 112.0)
        : (vehicle.isJeepneyOrBus ? 82.0 : 72.0);
    final double baseH = vehicle.isJeepneyOrBus ? 72.0 : 54.0;
    final double w = max(14.0, baseW * scale);
    final double h = max(10.0, baseH * scale);
    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, baseY),
        width: w * 1.08,
        height: max(3.0, 12.0 * scale),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );
    final double bodyBottom = baseY - 5.0 * scale;
    final double bodyTop = bodyBottom - h * 0.58;
    final double cabinTop = bodyBottom - h;
    // Lower chassis
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(x - w * 0.5, bodyTop, x + w * 0.5, bodyBottom),
        Radius.circular(max(2.0, 6.0 * scale)),
      ),
      Paint()..color = vehicle.bodyColor,
    );
    // Upper cabin / roof
    final double cabinInset = isSideView ? w * 0.16 : w * 0.14;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          x - w * 0.5 + cabinInset,
          cabinTop,
          x + w * 0.5 - cabinInset,
          bodyTop + 2.0 * scale,
        ),
        Radius.circular(max(2.0, 5.0 * scale)),
      ),
      Paint()..color = vehicle.bodyColor.withValues(alpha: 0.9),
    );
    // Windshield / Side Windows
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          x - w * 0.5 + cabinInset + 3.0 * scale,
          cabinTop + 3.0 * scale,
          x + w * 0.5 - cabinInset - 3.0 * scale,
          bodyTop - 1.0 * scale,
        ),
        Radius.circular(max(1.0, 3.0 * scale)),
      ),
      Paint()..color = const Color(0xFF263238),
    );
    // Tires
    final tirePaint = Paint()..color = const Color(0xFF111111);
    final double tireR = max(2.0, 7.0 * scale);
    if (isSideView) {
      canvas.drawCircle(Offset(x - w * 0.30, bodyBottom), tireR, tirePaint);
      canvas.drawCircle(Offset(x + w * 0.30, bodyBottom), tireR, tirePaint);
    } else {
      canvas.drawRect(
        Rect.fromLTWH(
          x - w * 0.46,
          bodyBottom - 3 * scale,
          10 * scale,
          6 * scale,
        ),
        tirePaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(
          x + w * 0.46 - 10 * scale,
          bodyBottom - 3 * scale,
          10 * scale,
          6 * scale,
        ),
        tirePaint,
      );
    }
    // Headlights (white/yellow if oncoming) or Taillights (red if ahead of you)
    if (!isSideView) {
      final Paint lightPaint = Paint()
        ..color = isFacingPlayer
            ? const Color(0xFFFFF59D)
            : (vehicle.speed < 15
                  ? const Color(0xFFFF1744)
                  : const Color(0xFFB71C1C));
      final double lightW = max(2.0, 11.0 * scale);
      final double lightH = max(1.5, 5.5 * scale);
      final double lightY = bodyTop + (bodyBottom - bodyTop) * 0.32;
      canvas.drawRect(
        Rect.fromLTWH(x - w * 0.42, lightY, lightW, lightH),
        lightPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(x + w * 0.42 - lightW, lightY, lightW, lightH),
        lightPaint,
      );
    }
  }
}
