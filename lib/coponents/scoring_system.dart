import 'dart:math';

import 'package:flutter/material.dart';

import '../game/driving_game.dart';
import 'car.dart';
import 'npc.dart';
import 'traffic_light.dart';
import 'stop_sign.dart';
import 'speed_limit_sign.dart';
import 'one_way.dart';
import 'no_u_turn.dart';

class ViolationRecord {
  final String component;
  final String message;
  final int deduction;

  ViolationRecord({
    required this.component,
    required this.message,
    required this.deduction,
  });
}

class ScoringSystem {
  int score = 100;

  static const int defaultRoadLimit = 50;
  int currentSpeedLimit = defaultRoadLimit;

  // Zone & Road Sign speed limit state
  String? _currentSpeedZoneId;
  int? _signOverrideLimit;
  Offset? _signOverrideOrigin;



  final List<ViolationRecord> violations = [];

  // Active HUD banner when a violation happens
  String? activeWarningText;
  double _warningBannerTimer = 0.0;

  // State trackers so each sign/zone only triggers once per pass
  final Set<WorldProp> _resolvedProps = {};
  final Set<WorldProp> _stoppedAtSign = {};
  final Map<WorldProp, double> _uTurnEntryAngles = {};
  double _speedViolationCooldown = 0.0;
  double _offRoadCooldown = 0.0;
  double _pedestrianCooldown = 0.0;

  bool get isPassed => score >= 80;

  // Add these fields to ScoringSystem:
  double _yellowBoxStopTimer = 0.0;
  double _scenarioRuleCooldown = 0.0;
  bool _reachedExpresswaySpeed = false;

  void reset() {
    score = 100;
    currentSpeedLimit = defaultRoadLimit;
    _currentSpeedZoneId = null;
    _signOverrideLimit = null;
    _signOverrideOrigin = null;
    violations.clear();
    activeWarningText = null;
    _warningBannerTimer = 0.0;
    _resolvedProps.clear();
    _stoppedAtSign.clear();
    _uTurnEntryAngles.clear();
    _speedViolationCooldown = 0.0;
    _offRoadCooldown = 0.0;
    _pedestrianCooldown = 0.0;
    _yellowBoxStopTimer = 0.0;
    _scenarioRuleCooldown = 0.0;
    _reachedExpresswaySpeed = false;
  }

  /// Main tick called from LTODrivingSim.update()
  void update(
    double dt, {
    required PlayerCar playerCar,
    required List<WorldProp> worldProps,
    required List<PedestrianNpc> npcs,
    required double signalTimer,
    required bool isOffRoad,
    required TileType Function(double wx, double wy) getTileAtWorld,
    required Map<String, Rect> scenarioZones,
    String? activeScenarioId,
  }) {
    // Tick down HUD alert & cooldown timers
    if (_warningBannerTimer > 0) {
      _warningBannerTimer -= dt;
      if (_warningBannerTimer <= 0) activeWarningText = null;
    }
    if (_speedViolationCooldown > 0) _speedViolationCooldown -= dt;
    if (_offRoadCooldown > 0) _offRoadCooldown -= dt;
    if (_pedestrianCooldown > 0) _pedestrianCooldown -= dt;

    // 1. Resolve road / zone / sign speed limit first
    _resolveRoadSpeedLimit(
      playerCar: playerCar,
      scenarioZones: scenarioZones,
    );

    // 2. Evaluate component-specific rules
    for (final prop in worldProps) {
      final double dist = hypot(
        playerCar.x - prop.worldX,
        playerCar.y - prop.worldY,
      );

      if (dist > 260) {
        _resolvedProps.remove(prop);
        _stoppedAtSign.remove(prop);
        _uTurnEntryAngles.remove(prop);
        continue;
      }

      switch (prop.kind) {
        case PropKind.trafficLight:
          _evaluateTrafficLightRule(
            prop: prop,
            dist: dist,
            playerCar: playerCar,
            signalTimer: signalTimer,
          );
          break;
        case PropKind.stopSign:
          _evaluateStopSignRule(prop: prop, dist: dist, playerCar: playerCar);
          break;
        case PropKind.speedLimitSign:
          _evaluateSpeedLimitSignRule(
            prop: prop,
            dist: dist,
            playerCar: playerCar,
          );
          break;
        case PropKind.oneWaySign:
          _evaluateOneWaySignRule(prop: prop, dist: dist, playerCar: playerCar);
          break;
        case PropKind.noUTurnSign:
          _evaluateNoUTurnSignRule(
            prop: prop,
            dist: dist,
            playerCar: playerCar,
          );
          break;
        default:
          break;
      }
    }

    // 3. Evaluate continuous speed, pedestrian & road discipline rules
    _evaluateActiveSpeedLimitRule(playerCar);
    _evaluatePedestrianRule(
      playerCar: playerCar,
      npcs: npcs,
      getTileAtWorld: getTileAtWorld,
    );
    _evaluateRoadDisciplineRule(playerCar: playerCar, isOffRoad: isOffRoad);

    // 4. Evaluate scenario-specific LTO rules
    _evaluateScenarioSpecificRules(
      dt: dt,
      activeScenarioId: activeScenarioId,
      playerCar: playerCar,
      npcs: npcs,
      getTileAtWorld: getTileAtWorld,
    );
  }

  /// Returns the fixed speed limit for any map zone
  int _getZoneSpeedLimit(String? zoneId) {
    switch (zoneId) {
      case 'zone_expressway':
        return 100;
      case 'zone_multilane':
        return 80;
      case 'zone_rotunda':
        return 30;
      case 'zone_school_pedestrian':
        return 20;
      default:
        return defaultRoadLimit; // Fixed 50 KM/H city road limit
    }
  }

  /// Resolves active speed limit from physical map zones & temporary sign overrides
  void _resolveRoadSpeedLimit({
    required PlayerCar playerCar,
    required Map<String, Rect> scenarioZones,
  }) {
    final Rect playerRect = Rect.fromCenter(
      center: Offset(playerCar.x, playerCar.y),
      width: 36,
      height: 36,
    );

    String? detectedZone;
    for (final entry in scenarioZones.entries) {
      if (playerRect.overlaps(entry.value)) {
        detectedZone = entry.key;
        break;
      }
    }

    if (detectedZone != _currentSpeedZoneId) {
      _currentSpeedZoneId = detectedZone;
      _signOverrideLimit = null;
      _signOverrideOrigin = null;
    }

    if (_signOverrideLimit != null && _signOverrideOrigin != null) {
      final double distFromSign = hypot(
        playerCar.x - _signOverrideOrigin!.dx,
        playerCar.y - _signOverrideOrigin!.dy,
      );
      if (distFromSign > 900) {
        _signOverrideLimit = null;
        _signOverrideOrigin = null;
      }
    }

    currentSpeedLimit =
        _signOverrideLimit ?? _getZoneSpeedLimit(_currentSpeedZoneId);
  }


  // =========================================================================
  // SEGMENT 1: TRAFFIC LIGHT RULE (Beating the Red Light)
  // =========================================================================
  void _evaluateTrafficLightRule({
    required WorldProp prop,
    required double dist,
    required PlayerCar playerCar,
    required double signalTimer,
  }) {
    if (_resolvedProps.contains(prop)) return;

    final bool facingPlayer = TrafficLightSystem.isPointingAtPlayer(
      lightX: prop.worldX,
      lightY: prop.worldY,
      facingAngle: prop.facingAngle,
      playerX: playerCar.x,
      playerY: playerCar.y,
    );

    if (!facingPlayer) return;

    final LightColor signal = TrafficLightSystem.getActiveSignal(
      signalTimer,
      isHorizontalRoad: prop.isHorizontalRoad,
    );

    // If the car crosses close past a RED light while moving
    if (dist < 75 && signal == LightColor.red && playerCar.displayKmh > 5) {
      _resolvedProps.add(prop);
      _recordViolation(
        component: 'Traffic Light',
        message: 'BEAT RED LIGHT (-15)',
        deduction: 15,
      );
    }
  }

  // =========================================================================
  // SEGMENT 2: STOP SIGN RULE (Failure to Make a Full Stop)
  // =========================================================================
  void _evaluateStopSignRule({
    required WorldProp prop,
    required double dist,
    required PlayerCar playerCar,
  }) {
    if (_resolvedProps.contains(prop)) return;

    final bool facingPlayer = StopSignComponent.isPointingAtPlayer(
      signX: prop.worldX,
      signY: prop.worldY,
      facingAngle: prop.facingAngle,
      playerX: playerCar.x,
      playerY: playerCar.y,
    );

    if (!facingPlayer) return;

    // Register a full stop anywhere inside the 160px approach zone
    if (dist < 160 && playerCar.displayKmh <= 2) {
      _stoppedAtSign.add(prop);
    }

    // If car drives right past the sign (< 55px) without ever coming to a stop
    if (dist < 55 &&
        !_stoppedAtSign.contains(prop) &&
        playerCar.displayKmh > 6) {
      _resolvedProps.add(prop);
      _recordViolation(
        component: 'Stop Sign',
        message: 'DISREGARDED STOP SIGN (-10)',
        deduction: 10,
      );
    }
  }

  // =========================================================================
  // SEGMENT 3: SPEED LIMIT SIGN RULE (Updates Limit & Checks Overspeeding)
  // =========================================================================
  void _evaluateSpeedLimitSignRule({
    required WorldProp prop,
    required double dist,
    required PlayerCar playerCar,
  }) {
    final bool facingPlayer = SpeedLimitSignComponent.isPointingAtPlayer(
      signX: prop.worldX,
      signY: prop.worldY,
      facingAngle: prop.facingAngle,
      playerX: playerCar.x,
      playerY: playerCar.y,
    );

    if (facingPlayer && dist < 120) {
      _signOverrideLimit = prop.speedLimit;
      _signOverrideOrigin = Offset(prop.worldX, prop.worldY);
      currentSpeedLimit = prop.speedLimit;
    }
  }


  void _evaluateActiveSpeedLimitRule(PlayerCar playerCar) {
    // Allow a +3 KM/H grace buffer above the posted limit
    if (playerCar.displayKmh > currentSpeedLimit + 3 &&
        _speedViolationCooldown <= 0) {
      _speedViolationCooldown = 5.0; // 5-second cooldown to slow down
      _recordViolation(
        component: 'Speed Limit',
        message: 'OVERSPEEDING > $currentSpeedLimit KM/H (-10)',
        deduction: 10,
      );
    }
  }

  // =========================================================================
  // SEGMENT 4: ONE-WAY SIGN RULE (Counterflow / Driving Against Traffic)
  // =========================================================================
  void _evaluateOneWaySignRule({
    required WorldProp prop,
    required double dist,
    required PlayerCar playerCar,
  }) {
    if (_resolvedProps.contains(prop) || dist > 110) return;

    final bool facingPlayer = OneWaySignComponent.isPointingAtPlayer(
      signX: prop.worldX,
      signY: prop.worldY,
      facingAngle: prop.facingAngle,
      playerX: playerCar.x,
      playerY: playerCar.y,
    );

    if (!facingPlayer || playerCar.displayKmh < 5) return;

    // Arrow vector relative to the sign's facing orientation
    final double allowedAngle =
        prop.facingAngle + (prop.oneWayRight ? -pi / 2 : pi / 2);
    final double alignment =
        cos(playerCar.angle) * cos(allowedAngle) +
        sin(playerCar.angle) * sin(allowedAngle);

    // Negative dot product means the car is driving opposite to the one-way arrow
    if (alignment < -0.5) {
      _resolvedProps.add(prop);
      _recordViolation(
        component: 'One-Way Sign',
        message: 'WRONG WAY / COUNTERFLOW (-15)',
        deduction: 15,
      );
    }
  }

  // =========================================================================
  // SEGMENT 5: NO U-TURN SIGN RULE (Illegal 180-Degree Turn)
  // =========================================================================
  void _evaluateNoUTurnSignRule({
    required WorldProp prop,
    required double dist,
    required PlayerCar playerCar,
  }) {
    if (_resolvedProps.contains(prop)) return;

    final bool facingPlayer = NoUTurnSignComponent.isPointingAtPlayer(
      signX: prop.worldX,
      signY: prop.worldY,
      facingAngle: prop.facingAngle,
      playerX: playerCar.x,
      playerY: playerCar.y,
    );

    // Record initial heading when entering the No U-Turn zone
    if (facingPlayer && dist < 150 && !_uTurnEntryAngles.containsKey(prop)) {
      _uTurnEntryAngles[prop] = playerCar.angle;
      return;
    }

    // Check if the car reversed direction (~145°+ turn) inside the zone
    if (_uTurnEntryAngles.containsKey(prop) && dist < 180) {
      final double entryAngle = _uTurnEntryAngles[prop]!;
      final double headingDot =
          cos(playerCar.angle) * cos(entryAngle) +
          sin(playerCar.angle) * sin(entryAngle);

      if (headingDot < -0.82 && playerCar.displayKmh > 4) {
        _resolvedProps.add(prop);
        _recordViolation(
          component: 'No U-Turn Sign',
          message: 'ILLEGAL U-TURN (-10)',
          deduction: 10,
        );
      }
    }
  }

  // =========================================================================
  // SEGMENT 6: PEDESTRIAN & ROAD DISCIPLINE RULES
  // =========================================================================
  void _evaluatePedestrianRule({
    required PlayerCar playerCar,
    required List npcs,
    required TileType Function(double wx, double wy) getTileAtWorld,
  }) {
    if (_pedestrianCooldown > 0 || playerCar.displayKmh <= 3) return;
    for (final npc in npcs) {
      final double dist = hypot(
        playerCar.x - npc.worldX,
        playerCar.y - npc.worldY,
      );
      if (dist < 48) {
        _pedestrianCooldown = 4.0;
        _recordViolation(
          component: 'Pedestrian Safety',
          message: 'FAILED TO YIELD TO PEDESTRIAN (-20)',
          deduction: 20,
        );
        break;
      }
    }
  }

  void _evaluateRoadDisciplineRule({
    required PlayerCar playerCar,
    required bool isOffRoad,
  }) {
    if (isOffRoad && playerCar.displayKmh > 5 && _offRoadCooldown <= 0) {
      _offRoadCooldown = 3.0;
      _recordViolation(
        component: 'Road Discipline',
        message: 'DRIVING ON SIDEWALK / GRASS (-5)',
        deduction: 5,
      );
    }
  }

  // =========================================================================
  // SEGMENT 7: SCENARIO-SPECIFIC LTO RULES (All 10 Scenarios)
  // =========================================================================
  void _evaluateScenarioSpecificRules({
    required double dt,
    required String? activeScenarioId,
    required PlayerCar playerCar,
    required List<PedestrianNpc> npcs,
    required TileType Function(double wx, double wy) getTileAtWorld,
  }) {
    if (_scenarioRuleCooldown > 0) {
      _scenarioRuleCooldown -= dt;
      return;
    }
    if (activeScenarioId == null) return;

    final TileType currentTile = getTileAtWorld(playerCar.x, playerCar.y);

    switch (activeScenarioId) {
      case 'zone_intersection':
        // Do Not Block the Yellow Box (Intersection)
        if (currentTile == TileType.intersection && playerCar.displayKmh <= 2) {
          _yellowBoxStopTimer += dt;
          if (_yellowBoxStopTimer >= 1.2) {
            _yellowBoxStopTimer = 0.0;
            _scenarioRuleCooldown = 4.0;
            _recordViolation(
              component: 'Yellow Box',
              message: 'DO NOT STOP IN YELLOW BOX (-15)',
              deduction: 15,
            );
          }
        } else {
          _yellowBoxStopTimer = 0.0;
        }
        break;

      case 'zone_expressway':
        // Expressway Minimum Speed (40 KM/H min once merged)
        if (playerCar.displayKmh >= 45) _reachedExpresswaySpeed = true;
        if (_reachedExpresswaySpeed && playerCar.displayKmh < 38) {
          _scenarioRuleCooldown = 5.0;
          _recordViolation(
            component: 'Expressway',
            message: 'BELOW 40 KM/H MIN SPEED (-10)',
            deduction: 10,
          );
        }
        break;

      case 'zone_overtaking':
      case 'zone_railroad':
        // Crossing solid yellow center line where overtaking is prohibited
        if ((currentTile == TileType.centerLineH ||
                currentTile == TileType.centerLineV) &&
            playerCar.displayKmh > 10) {
          _scenarioRuleCooldown = 4.0;
          _recordViolation(
            component: 'Pavement Lines',
            message: 'CROSSED SOLID NO-PASSING LINE (-15)',
            deduction: 15,
          );
        }
        break;

      case 'zone_school_pedestrian':
        // Must yield at crosswalks when pedestrians are nearby
        final bool onCrosswalk =
            currentTile == TileType.crosswalkH ||
            currentTile == TileType.crosswalkV;
        if (onCrosswalk && playerCar.displayKmh > 12) {
          final bool pedNear = npcs.any(
            (n) => hypot(playerCar.x - n.worldX, playerCar.y - n.worldY) < 120,
          );
          if (pedNear) {
            _scenarioRuleCooldown = 4.0;
            _recordViolation(
              component: 'Pedestrian Lane',
              message: 'DID NOT YIELD AT CROSSWALK (-15)',
              deduction: 15,
            );
          }
        }
        break;

      case 'zone_rotunda':
        // Must slow down below 25 KM/H when entering a Rotunda
        if (currentTile == TileType.intersection && playerCar.displayKmh > 25) {
          _scenarioRuleCooldown = 4.0;
          _recordViolation(
            component: 'Rotunda',
            message: 'ENTERED ROTUNDA TOO FAST (-10)',
            deduction: 10,
          );
        }
        break;

      case 'zone_parking':
        // No stopping/parking directly inside an intersection or crosswalk
        if ((currentTile == TileType.intersection ||
                currentTile == TileType.crosswalkH ||
                currentTile == TileType.crosswalkV) &&
            playerCar.displayKmh <= 1) {
          _scenarioRuleCooldown = 4.0;
          _recordViolation(
            component: 'No Parking Zone',
            message: 'ILLEGAL STOPPING NEAR CROSSWALK/JUNCTION (-10)',
            deduction: 10,
          );
        }
        break;

      case 'zone_multilane':
        // Weaving across lane dividers at high speed without slowing
        if ((currentTile == TileType.laneLineH ||
                currentTile == TileType.laneLineV) &&
            playerCar.displayKmh > 55) {
          _scenarioRuleCooldown = 4.0;
          _recordViolation(
            component: 'Lane Discipline',
            message: 'UNSAFE HIGH-SPEED LANE CROSSING (-10)',
            deduction: 10,
          );
        }
        break;

      case 'zone_narrow_bridge':
      case 'zone_roadworks':
        // Must stay strictly centered in lane (avoiding center line & curbs)
        if ((currentTile == TileType.centerLineH ||
                currentTile == TileType.centerLineV) &&
            playerCar.displayKmh > 15) {
          _scenarioRuleCooldown = 4.0;
          _recordViolation(
            component: 'Narrow / Work Zone',
            message: 'FAILED TO KEEP RIGHT IN NARROW ZONE (-10)',
            deduction: 10,
          );
        }
        break;

      default:
        break;
    }
  }

  // =========================================================================
  // SCORE DEDUCTION & HUD RENDERER
  // =========================================================================
  void _recordViolation({
    required String component,
    required String message,
    required int deduction,
  }) {
    score = max(0, score - deduction);
    violations.add(
      ViolationRecord(
        component: component,
        message: message,
        deduction: deduction,
      ),
    );
    activeWarningText = message;
    _warningBannerTimer = 3.0;
  }

  /// Draws the Score & Active Speed Limit badge + Violation Alert Banner
  void renderHUD(Canvas canvas, double screenWidth) {
    // Top-left Score & Speed Limit Pill (sits right next to your speedometer)
    final scoreBg = RRect.fromRectAndRadius(
      const Rect.fromLTWH(230, 24, 185, 100),
      const Radius.circular(12),
    );
    canvas.drawRRect(
      scoreBg,
      Paint()..color = Colors.black.withValues(alpha: 0.65),
    );
    final Color scoreColor = score >= 80
        ? Colors.greenAccent
        : (score >= 60 ? Colors.orangeAccent : Colors.redAccent);
    final scorePainter = TextPainter(
      text: TextSpan(
        text: 'SCORE: $score',
        style: TextStyle(
          color: scoreColor,
          fontSize: 20,
          fontWeight: FontWeight.w900,
          fontFamily: 'monospace',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    scorePainter.paint(canvas, const Offset(244, 34));
    final limitPainter = TextPainter(
      text: TextSpan(
        text: 'LIMIT: $currentSpeedLimit KM/H',
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    limitPainter.paint(canvas, const Offset(244, 66));
    // Top-center Red Violation Alert Banner when an infraction occurs
    if (activeWarningText != null) {
      const double bannerW = 340;
      const double bannerH = 44;
      final double bannerX = (screenWidth - bannerW) / 2;
      final bannerRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(bannerX, 24, bannerW, bannerH),
        const Radius.circular(10),
      );
      canvas.drawRRect(
        bannerRect,
        Paint()..color = const Color(0xFFD32F2F).withValues(alpha: 0.92),
      );
      canvas.drawRRect(
        bannerRect,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      final alertPainter = TextPainter(
        text: TextSpan(
          text: '⚠ $activeWarningText',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      alertPainter.paint(
        canvas,
        Offset(
          bannerX + (bannerW - alertPainter.width) / 2,
          24 + (bannerH - alertPainter.height) / 2,
        ),
      );
    }
  }
}

double hypot(double dx, double dy) => sqrt(dx * dx + dy * dy);
