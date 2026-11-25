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
import 'school_zone.dart';
import 'pedestrian_crossing.dart';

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
  double _signOverrideRange = 900.0;

  final List<ViolationRecord> violations = [];

  // Active HUD banner when a violation happens
  String? activeWarningText;
  double _warningBannerTimer = 0.0;

  // Live Stop Sign HUD indicator state
  bool _showStopSignHud = false;
  double _activeStopHoldSeconds = 0.0;
  bool _activeStopCompleted = false;

  // State trackers so each sign/zone only triggers once per pass
  final Set<WorldProp> _resolvedProps = {};
  final Set<WorldProp> _stoppedAtSign = {};
  final Map<WorldProp, double> _stopSignHoldTimers = {};
  final Map<WorldProp, double> _uTurnEntryAngles = {};
  double _speedViolationCooldown = 0.0;
  double _offRoadCooldown = 0.0;
  double _pedestrianCooldown = 0.0;
  double _roadMarkingCooldown = 0.0;

  // Track previous lateral side inside white_solid zones to detect illegal lane changes
  RoadMarkingZone? _lastRoadZone;
  bool? _wasOnPositiveSideOfSolidWhite;

  bool get isPassed => score >= 80;

  double _yellowBoxStopTimer = 0.0;
  double _scenarioRuleCooldown = 0.0;
  bool _reachedExpresswaySpeed = false;

  void reset() {
    score = 100;
    currentSpeedLimit = defaultRoadLimit;
    _currentSpeedZoneId = null;
    _signOverrideLimit = null;
    _signOverrideOrigin = null;
    _signOverrideRange = 900.0;
    violations.clear();
    activeWarningText = null;
    _warningBannerTimer = 0.0;
    _showStopSignHud = false;
    _activeStopHoldSeconds = 0.0;
    _activeStopCompleted = false;
    _resolvedProps.clear();
    _stoppedAtSign.clear();
    _stopSignHoldTimers.clear();
    _uTurnEntryAngles.clear();
    _speedViolationCooldown = 0.0;
    _offRoadCooldown = 0.0;
    _pedestrianCooldown = 0.0;
    _roadMarkingCooldown = 0.0;
    _lastRoadZone = null;
    _wasOnPositiveSideOfSolidWhite = null;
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
    List<RoadMarkingZone> roadZones = const [],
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
    if (_roadMarkingCooldown > 0) _roadMarkingCooldown -= dt;

    // Reset Stop Sign HUD state each tick; _evaluateStopSignRule sets it when in approach zone
    _showStopSignHud = false;
    _activeStopHoldSeconds = 0.0;
    _activeStopCompleted = false;

    // 1. Resolve road / zone / sign speed limit first
    _resolveRoadSpeedLimit(playerCar: playerCar, scenarioZones: scenarioZones);

    // 2. Evaluate component-specific rules
    for (final prop in worldProps) {
      final double dist = hypot(
        playerCar.x - prop.worldX,
        playerCar.y - prop.worldY,
      );

      // Wider evaluation windows for far-side traffic lights and wide U-turns
      double maxEvalDist = 320.0;
      if (prop.kind == PropKind.trafficLight) {
        maxEvalDist = 750.0;
      } else if (prop.kind == PropKind.noUTurnSign) {
        maxEvalDist = 480.0;
      }

      if (dist > maxEvalDist) {
        _resolvedProps.remove(prop);
        _stoppedAtSign.remove(prop);
        _stopSignHoldTimers.remove(prop);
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
          _evaluateStopSignRule(
            dt: dt,
            prop: prop,
            dist: dist,
            playerCar: playerCar,
          );
          break;
        case PropKind.speedLimitSign:
          _evaluateSpeedLimitSignRule(
            prop: prop,
            dist: dist,
            playerCar: playerCar,
          );
          break;
        case PropKind.schoolZoneSign:
          _evaluateSchoolZoneSignRule(
            prop: prop,
            dist: dist,
            playerCar: playerCar,
          );
          break;
        case PropKind.pedestrianCrossingSign:
          _evaluatePedestrianCrossingSignRule(
            prop: prop,
            dist: dist,
            playerCar: playerCar,
            npcs: npcs,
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

    // 3. Evaluate continuous speed, pedestrian, road-marking zone & discipline rules
    _evaluateActiveSpeedLimitRule(playerCar);
    _evaluatePedestrianRule(
      playerCar: playerCar,
      npcs: npcs,
      getTileAtWorld: getTileAtWorld,
    );
    _evaluateRoadDisciplineRule(playerCar: playerCar, isOffRoad: isOffRoad);
    _evaluateRoadMarkingZones(playerCar: playerCar, roadZones: roadZones);

    // 4. Evaluate scenario-specific LTO rules
    _evaluateScenarioSpecificRules(
      dt: dt,
      activeScenarioId: activeScenarioId,
      playerCar: playerCar,
      npcs: npcs,
      getTileAtWorld: getTileAtWorld,
      scenarioZones: scenarioZones,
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
      if (distFromSign > _signOverrideRange) {
        _signOverrideLimit = null;
        _signOverrideOrigin = null;
      }
    }

    currentSpeedLimit =
        _signOverrideLimit ?? _getZoneSpeedLimit(_currentSpeedZoneId);
  }

  // =========================================================================
  // SEGMENT 1: TRAFFIC LIGHT RULE (Beating the Red Light at Intersection Entry)
  // =========================================================================
  void _evaluateTrafficLightRule({
    required WorldProp prop,
    required double dist,
    required PlayerCar playerCar,
    required double signalTimer,
  }) {
    if (_resolvedProps.contains(prop)) return;

    final double faceX = cos(prop.facingAngle);
    final double faceY = sin(prop.facingAngle);

    final double headingDot =
        cos(playerCar.angle) * faceX + sin(playerCar.angle) * faceY;
    if (headingDot > -0.70) return;

    final double dx = playerCar.x - prop.worldX;
    final double dy = playerCar.y - prop.worldY;

    final double forwardDistFromPole = dx * faceX + dy * faceY;
    final double lateralDist = (dx * -faceY + dy * faceX).abs();
    if (lateralDist > 420) return;

    final LightColor signal = TrafficLightSystem.getActiveSignal(
      signalTimer,
      isHorizontalRoad: prop.isHorizontalRoad,
    );

    if (signal == LightColor.red &&
        forwardDistFromPole >= 480 &&
        forwardDistFromPole <= 660 &&
        playerCar.displayKmh > 5) {
      _resolvedProps.add(prop);
      _recordViolation(
        component: 'Traffic Light',
        message: 'BEAT RED LIGHT (-15)',
        deduction: 15,
      );
    }
  }

  // =========================================================================
  // SEGMENT 2: STOP SIGN RULE (Must Make a Full Stop for Minimum 2 Seconds)
  // =========================================================================
  void _evaluateStopSignRule({
    required double dt,
    required WorldProp prop,
    required double dist,
    required PlayerCar playerCar,
  }) {
    if (_resolvedProps.contains(prop)) return;
    final double faceX = cos(prop.facingAngle);
    final double faceY = sin(prop.facingAngle);
    // Must be approaching the front face of the stop sign
    final double headingDot =
        cos(playerCar.angle) * faceX + sin(playerCar.angle) * faceY;
    if (headingDot > -0.60) return;
    final double dx = playerCar.x - prop.worldX;
    final double dy = playerCar.y - prop.worldY;
    // Signed distance in front of the sign (+ = before sign, - = past sign)
    final double forwardDist = dx * faceX + dy * faceY;
    final double lateralDist = (dx * -faceY + dy * faceX).abs();
    // Must be on the same road corridor
    if (lateralDist > 260) return;
    // 1. Inside the 240px approach zone before the stop line: accumulate stop time & show HUD
    if (forwardDist >= -20 && forwardDist <= 240) {
      double held = _stopSignHoldTimers[prop] ?? 0.0;
      if (playerCar.displayKmh <= 2) {
        held += dt;
        _stopSignHoldTimers[prop] = held;
        if (held >= 2.0) {
          _stoppedAtSign.add(prop);
        }
      }
      // Show live indicator while in front of the sign; disappears once car passes it
      _showStopSignHud = true;
      _activeStopHoldSeconds = held.clamp(0.0, 2.0);
      _activeStopCompleted = _stoppedAtSign.contains(prop);
    }
    // 2. Once the car passes beyond the stop sign (forwardDist < -25) without holding 2s
    if (forwardDist < -25 && forwardDist >= -140) {
      if (!_stoppedAtSign.contains(prop) && playerCar.displayKmh > 4) {
        _resolvedProps.add(prop);
        _recordViolation(
          component: 'Stop Sign',
          message: 'DID NOT YIELD TO STOP SIGN (-10)',
          deduction: 10,
        );
      }
    }
  }

  // =========================================================================
  // SEGMENT 3: SPEED LIMIT & SCHOOL ZONE SIGN RULES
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
    if (facingPlayer && dist < 240) {
      _signOverrideLimit = prop.speedLimit;
      _signOverrideOrigin = Offset(prop.worldX, prop.worldY);
      _signOverrideRange = 900.0;
      currentSpeedLimit = prop.speedLimit;
    }
  }

  void _evaluateSchoolZoneSignRule({
    required WorldProp prop,
    required double dist,
    required PlayerCar playerCar,
  }) {
    final bool facingPlayer = SchoolZoneSignComponent.isPointingAtPlayer(
      signX: prop.worldX,
      signY: prop.worldY,
      facingAngle: prop.facingAngle,
      playerX: playerCar.x,
      playerY: playerCar.y,
    );
    if (facingPlayer && dist < 240) {
      _signOverrideLimit = 20;
      _signOverrideOrigin = Offset(prop.worldX, prop.worldY);
      _signOverrideRange = 1100.0;
      currentSpeedLimit = 20;
    }
  }

  void _evaluateActiveSpeedLimitRule(PlayerCar playerCar) {
    if (playerCar.displayKmh > currentSpeedLimit + 3 &&
        _speedViolationCooldown <= 0) {
      _speedViolationCooldown = 5.0;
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
    if (_resolvedProps.contains(prop) || dist > 220) return;
    final bool facingPlayer = OneWaySignComponent.isPointingAtPlayer(
      signX: prop.worldX,
      signY: prop.worldY,
      facingAngle: prop.facingAngle,
      playerX: playerCar.x,
      playerY: playerCar.y,
    );
    if (!facingPlayer || playerCar.displayKmh < 5) return;
    final double driverHeading = prop.facingAngle + pi;
    final double allowedAngle =
        driverHeading + (prop.oneWayRight ? pi / 2 : -pi / 2);
    final double alignment =
        cos(playerCar.angle) * cos(allowedAngle) +
        sin(playerCar.angle) * sin(allowedAngle);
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
    if (facingPlayer && dist < 260 && !_uTurnEntryAngles.containsKey(prop)) {
      _uTurnEntryAngles[prop] = playerCar.angle;
      return;
    }
    if (_uTurnEntryAngles.containsKey(prop) && dist < 450) {
      final double entryAngle = _uTurnEntryAngles[prop]!;
      final double headingDot =
          cos(playerCar.angle) * cos(entryAngle) +
          sin(playerCar.angle) * sin(entryAngle);
      if (headingDot < -0.80 && playerCar.displayKmh > 4) {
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
  // SEGMENT 6: PEDESTRIAN, CROSSWALK & ROAD DISCIPLINE RULES
  // =========================================================================
  void _evaluatePedestrianCrossingSignRule({
    required WorldProp prop,
    required double dist,
    required PlayerCar playerCar,
    required List npcs,
  }) {
    if (_resolvedProps.contains(prop) || _pedestrianCooldown > 0) return;
    final bool facingPlayer =
        PedestrianCrossingSignComponent.isPointingAtPlayer(
          signX: prop.worldX,
          signY: prop.worldY,
          facingAngle: prop.facingAngle,
          playerX: playerCar.x,
          playerY: playerCar.y,
        );
    if (!facingPlayer || dist > 220) return;
    final bool pedNearCrossing = npcs.any(
      (n) => hypot(playerCar.x - n.worldX, playerCar.y - n.worldY) < 150,
    );
    if (pedNearCrossing && playerCar.displayKmh > 12) {
      _resolvedProps.add(prop);
      _pedestrianCooldown = 4.0;
      _recordViolation(
        component: 'Pedestrian Crossing',
        message: 'FAILED TO YIELD AT PEDESTRIAN CROSSING (-15)',
        deduction: 15,
      );
    }
  }

  void _evaluatePedestrianRule({
    required PlayerCar playerCar,
    required List npcs,
    required TileType Function(double wx, double wy) getTileAtWorld,
  }) {
    if (_pedestrianCooldown > 0 || playerCar.displayKmh <= 3) return;
    final TileType currentTile = getTileAtWorld(playerCar.x, playerCar.y);
    final bool onCrosswalk =
        currentTile == TileType.crosswalkH ||
        currentTile == TileType.crosswalkV;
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
      } else if (onCrosswalk && dist < 130 && playerCar.displayKmh > 10) {
        _pedestrianCooldown = 4.0;
        _recordViolation(
          component: 'Pedestrian Crossing',
          message: 'DID NOT YIELD AT CROSSWALK (-15)',
          deduction: 15,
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
  // SEGMENT 7: ROAD MARKING ZONES (Yellow/White Solid & Broken + One-Way)
  // =========================================================================
  void _evaluateRoadMarkingZones({
    required PlayerCar playerCar,
    required List roadZones,
  }) {
    if (playerCar.displayKmh < 6) return;
    final Offset pos = Offset(playerCar.x, playerCar.y);
    RoadMarkingZone? activeZone;
    for (final z in roadZones) {
      if (z.bounds.contains(pos)) {
        activeZone = z;
        break;
      }
    }
    if (activeZone == null) {
      _lastRoadZone = null;
      _wasOnPositiveSideOfSolidWhite = null;
      return;
    }
    if (!activeZone.isTwoWay && activeZone.oneWayAngle != null) {
      final double dot =
          cos(playerCar.angle) * cos(activeZone.oneWayAngle!) +
          sin(playerCar.angle) * sin(activeZone.oneWayAngle!);
      if (dot < -0.5 && _roadMarkingCooldown <= 0) {
        _roadMarkingCooldown = 4.5;
        _recordViolation(
          component: 'One-Way Road',
          message: 'WRONG WAY ON ONE-WAY STREET (-15)',
          deduction: 15,
        );
        return;
      }
      if (!activeZone.allowLaneChange) {
        final bool onPositiveSide = activeZone.isHorizontal
            ? playerCar.y >= activeZone.bounds.center.dy
            : playerCar.x >= activeZone.bounds.center.dx;
        if (_lastRoadZone == activeZone &&
            _wasOnPositiveSideOfSolidWhite != null &&
            _wasOnPositiveSideOfSolidWhite != onPositiveSide &&
            _roadMarkingCooldown <= 0) {
          _roadMarkingCooldown = 4.0;
          _recordViolation(
            component: 'Solid White Line',
            message: 'ILLEGAL LANE CHANGE ON SOLID WHITE (-10)',
            deduction: 10,
          );
        }
        _wasOnPositiveSideOfSolidWhite = onPositiveSide;
      } else {
        _wasOnPositiveSideOfSolidWhite = null;
      }
    } else if (activeZone.isTwoWay) {
      _wasOnPositiveSideOfSolidWhite = null;
      final double roadSpan = activeZone.isHorizontal
          ? activeZone.bounds.height
          : activeZone.bounds.width;
      final double centerBuffer = max(28.0, roadSpan * 0.14);
      bool inOncomingHalf = false;
      if (activeZone.isHorizontal) {
        final bool headingEast = cos(playerCar.angle) > 0.65;
        final bool headingWest = cos(playerCar.angle) < -0.65;
        if (headingEast &&
            playerCar.y < activeZone.bounds.center.dy - centerBuffer) {
          inOncomingHalf = true;
        } else if (headingWest &&
            playerCar.y > activeZone.bounds.center.dy + centerBuffer) {
          inOncomingHalf = true;
        }
      } else {
        final bool headingSouth = sin(playerCar.angle) > 0.65;
        final bool headingNorth = sin(playerCar.angle) < -0.65;
        if (headingSouth &&
            playerCar.x > activeZone.bounds.center.dx + centerBuffer) {
          inOncomingHalf = true;
        } else if (headingNorth &&
            playerCar.x < activeZone.bounds.center.dx - centerBuffer) {
          inOncomingHalf = true;
        }
      }
      if (inOncomingHalf && _roadMarkingCooldown <= 0) {
        _roadMarkingCooldown = 4.5;
        if (!activeZone.allowOvertake) {
          _recordViolation(
            component: 'Solid Yellow Line',
            message: 'CROSSED SOLID YELLOW LINE (-15)',
            deduction: 15,
          );
        } else {
          _recordViolation(
            component: 'Road Discipline',
            message: 'COUNTERFLOWING IN ONCOMING LANE (-10)',
            deduction: 10,
          );
        }
      }
    }
    _lastRoadZone = activeZone;
  }

  // =========================================================================
  // SEGMENT 8: SCENARIO-SPECIFIC LTO RULES
  // =========================================================================
  void _evaluateScenarioSpecificRules({
    required double dt,
    required String? activeScenarioId,
    required PlayerCar playerCar,
    required List npcs,
    required TileType Function(double wx, double wy) getTileAtWorld,
    required Map<String, Rect> scenarioZones,
  }) {
    if (_scenarioRuleCooldown > 0) {
      _scenarioRuleCooldown -= dt;
      return;
    }
    if (activeScenarioId == null) return;
    final TileType currentTile = getTileAtWorld(playerCar.x, playerCar.y);
    switch (activeScenarioId) {
      case 'zone_intersection':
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
      case 'zone_school_pedestrian':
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
        final Rect? rotunda = scenarioZones['zone_rotunda'];
        if (rotunda != null && playerCar.displayKmh > 6) {
          final double dx = playerCar.x - rotunda.center.dx;
          final double dy = playerCar.y - rotunda.center.dy;
          final double ccwDot =
              cos(playerCar.angle) * dy + sin(playerCar.angle) * (-dx);
          if (ccwDot < -0.55) {
            _scenarioRuleCooldown = 4.5;
            _recordViolation(
              component: 'Rotunda',
              message: 'WRONG WAY IN ROTUNDA (GO CCW) (-15)',
              deduction: 15,
            );
          }
        }
        break;
      case 'zone_parking':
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

  /// Draws the Score & Active Speed Limit badge + Violation & Stop Sign HUD Banners
  void renderHUD(Canvas canvas, double screenWidth) {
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
    double topBannerY = 24.0;
    if (activeWarningText != null) {
      const double bannerW = 360;
      const double bannerH = 44;
      final double bannerX = (screenWidth - bannerW) / 2;
      final bannerRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(bannerX, topBannerY, bannerW, bannerH),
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
          topBannerY + (bannerH - alertPainter.height) / 2,
        ),
      );
      topBannerY += bannerH + 8.0;
    }
    // Live Stop Sign Hold Indicator at top-middle of screen
    if (_showStopSignHud) {
      const double stopW = 330;
      const double stopH = 48;
      final double stopX = (screenWidth - stopW) / 2;
      final stopRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(stopX, topBannerY, stopW, stopH),
        const Radius.circular(10),
      );
      final Color bgColor = _activeStopCompleted
          ? const Color(0xFF1B5E20).withValues(alpha: 0.92)
          : (_activeStopHoldSeconds > 0
                ? const Color(0xFFE65100).withValues(alpha: 0.92)
                : const Color(0xFFB71C1C).withValues(alpha: 0.90));
      canvas.drawRRect(stopRect, Paint()..color = bgColor);
      canvas.drawRRect(
        stopRect,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      final String label = _activeStopCompleted
          ? '✅ STOP COMPLETE — SAFE TO PROCEED'
          : (_activeStopHoldSeconds > 0
                ? '🛑 FULL STOP: ${_activeStopHoldSeconds.toStringAsFixed(1)}s / 2.0s'
                : '🛑 STOP SIGN AHEAD — HOLD 2.0s');
      final stopPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13.5,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      stopPainter.paint(
        canvas,
        Offset(
          stopX + (stopW - stopPainter.width) / 2,
          topBannerY + (stopH - stopPainter.height) / 2 - 4,
        ),
      );
      // Progress bar along bottom of the banner
      final double progress = (_activeStopHoldSeconds / 2.0).clamp(0.0, 1.0);
      const double barMargin = 14.0;
      final double barMaxW = stopW - barMargin * 2;
      final double barY = topBannerY + stopH - 8.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(stopX + barMargin, barY, barMaxW, 4),
          const Radius.circular(2),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.25),
      );
      if (progress > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(stopX + barMargin, barY, barMaxW * progress, 4),
            const Radius.circular(2),
          ),
          Paint()
            ..color = _activeStopCompleted
                ? Colors.greenAccent
                : Colors.amberAccent,
        );
      }
    }
  }
}

double hypot(double dx, double dy) => sqrt(dx * dx + dy * dy);
