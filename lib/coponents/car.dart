import 'dart:math';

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

  /// Current transmission gear label ('D', 'R', or 'N')
  String get currentGear => speed > 1 ? 'D' : (speed < -1 ? 'R' : 'N');

  /// Handles both WASD and Arrow keys for driving
  bool handleKeyEvent(Set<LogicalKeyboardKey> keysPressed) {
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
    // Acceleration & braking
    if (_keyUp) {
      speed += accel * dt;
    } else if (_keyDown) {
      if (speed > 0) {
        speed -= braking * dt;
      } else {
        speed -= accel * 0.5 * dt;
      }
    } else {
      if (speed > 0) {
        speed = max(0, speed - friction * dt);
      } else if (speed < 0) {
        speed = min(0, speed + friction * dt);
      }
    }

    // Off-road drag when driving on grass or sidewalk
    if (isOffRoad && speed > offRoadMaxSpeed) {
      speed = max(offRoadMaxSpeed, speed - offRoadDrag * dt);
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
      if (prop.kind != PropKind.trafficLight && prop.kind != PropKind.tree) {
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

  /// Renders the behind-the-car view at the bottom center of the screen
  void render(
    Canvas canvas, {
    required double screenWidth,
    required double screenHeight,
    required bool isOffRoad,
  }) {
    final paint = Paint()..color = Colors.red;
    final carWidth = screenWidth * 0.085;
    final carHeight = screenHeight * 0.13;

    final double bump = (isOffRoad && speed.abs() > 10)
        ? sin(x + y) * 2.5
        : 0.0;

    double steerOffset = 0;
    if (_keyLeft && speed != 0) steerOffset = -10;
    if (_keyRight && speed != 0) steerOffset = 10;

    final rect = Rect.fromCenter(
      center: Offset(
        (screenWidth * 0.5) + steerOffset,
        (screenHeight * 0.86) + bump,
      ),
      width: carWidth,
      height: carHeight,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      paint,
    );
  }
}
