import 'dart:math';

import 'package:flutter/material.dart';

import 'scoring_system.dart';

class DrivingScenario {
  final String id; // Matches Tiled object name (e.g., "zone_intersection")
  final String title; // Exact scenario title from your guide
  final String description; // Shown only while this quest is active
  final int speedLimit; // Scenario-specific speed cap (KM/H)

  const DrivingScenario({
    required this.id,
    required this.title,
    required this.description,
    this.speedLimit = 40,
  });
}

class QuestProgress {
  final DrivingScenario scenario;
  int? recordedScore;
  bool isCompleted = false;
  bool isFailed = false;

  QuestProgress(this.scenario);
}

class ScenarioManager {
  /// 10 Scenarios drawn directly from your LTO Situational Guide PDF
  static const List<DrivingScenario> allScenarios = [
    DrivingScenario(
      id: 'zone_intersection',
      title: 'Navigating Your First Busy Intersection',
      description: 'Obey the traffic light, stop behind the white line on red, and never stop inside the yellow box.',
      speedLimit: 40,
    ),
    DrivingScenario(
      id: 'zone_expressway',
      title: 'Merging onto an Expressway',
      description: 'Merge smoothly across the continuity lines and maintain speed between 40 min and 100 max KM/H.',
      speedLimit: 100,
    ),
    DrivingScenario(
      id: 'zone_overtaking',
      title: 'Overtaking Safely on a Two-Lane Provincial Road',
      description: 'Do not overtake on solid lines or blind curves; obey speed limits until the restriction ends.',
      speedLimit: 60,
    ),
    DrivingScenario(
      id: 'zone_rotunda',
      title: 'Approaching a Rotunda (Roundabout)',
      description: 'Slow down at the holding lines, yield to vehicles inside the circle, and enter counter-clockwise.',
      speedLimit: 30,
    ),
    DrivingScenario(
      id: 'zone_school_pedestrian',
      title: 'Driving Through a School & Pedestrian Zone',
      description: 'You turn onto a street near a local school and hospital. Slow down and yield at pedestrian lanes.',
      speedLimit: 20,
    ),
    DrivingScenario(
      id: 'zone_roadworks',
      title: 'Navigating Road Construction (Roadworks)',
      description: 'Slow down for men at work, follow transition lines, and pass on the safe side of hazard markers.',
      speedLimit: 40,
    ),
    DrivingScenario(
      id: 'zone_parking',
      title: 'Finding a Legal Place to Park or Drop Off',
      description: 'Avoid red/yellow curbs, fire hydrants, and loading bays; pull completely inside a legal parking bay.',
      speedLimit: 30,
    ),
    DrivingScenario(
      id: 'zone_multilane',
      title: 'Sharing Multi-Lane City Avenues',
      description: 'Stay out of Bus/PUJ and bicycle lanes, and cross only at broken lines when turning right.',
      speedLimit: 60,
    ),
    DrivingScenario(
      id: 'zone_narrow_bridge',
      title: 'Crossing Narrow Bridges & Two-Way Transitions',
      description: 'Slow down where the divided road ends and keep within the black-and-white bridge width markers.',
      speedLimit: 40,
    ),
    DrivingScenario(
      id: 'zone_railroad',
      title: 'Approaching a Railroad Crossing',
      description: 'Slow down at the advance warning sign, never overtake on the tracks, and yield if visibility is blocked.',
      speedLimit: 30,
    ),
  ];

  final List<QuestProgress> activeQuests = [];
  int currentQuestIndex = 0;
  bool isInActiveZone = false;

  // Instructor banner & end-of-exam state
  String? instructorToast;
  double _toastTimer = 0.0;
  bool isExamFinished = false;
  double finalAverageScore = 0.0;

  bool get isExamPassed => finalAverageScore > 70.0;

  QuestProgress? get currentQuest => currentQuestIndex < activeQuests.length
      ? activeQuests[currentQuestIndex]
      : null;

  /// Picks 4 random quests out of the 10 and resets the exam state
  // void startNewExam(ScoringSystem scoringSystem) {
  //   final List<DrivingScenario> shuffled = List.of(allScenarios)
  //     ..shuffle(Random());
  //   activeQuests
  //     ..clear()
  //     ..addAll(shuffled.take(4).map((s) => QuestProgress(s)));

  //   currentQuestIndex = 0;
  //   isInActiveZone = false;
  //   isExamFinished = false;
  //   finalAverageScore = 0.0;
  //   scoringSystem.reset();
  //   scoringSystem.currentSpeedLimit = activeQuests.first.scenario.speedLimit;

  //   _showInstructorMessage(
  //     'Instructor: Complete the 4 driving scenarios. Good luck!',
  //   );
  // }


  /// Picks up to 4 random quests from the zones actually placed on the map
  void startNewExam(
    ScoringSystem scoringSystem,
    Map<String, Rect> availableZones,
  ) {
    final List<DrivingScenario> available = allScenarios
        .where((s) => availableZones.containsKey(s.id))
        .toList();

    final List<DrivingScenario> pool =
        available.isNotEmpty ? available : List.of(allScenarios);
    pool.shuffle(Random());

    activeQuests
      ..clear()
      ..addAll(pool.take(min(4, pool.length)).map((s) => QuestProgress(s)));

    currentQuestIndex = 0;
    isInActiveZone = false;
    isExamFinished = false;
    finalAverageScore = 0.0;
    scoringSystem.reset();


    _showInstructorMessage(
      'Instructor: Complete the ${activeQuests.length} driving scenarios. Good luck!',
    );
  }

  /// Called every frame from LTODrivingSim.update()
  void update(
    double dt, {
    required Rect playerCarRect,
    required Map<String, Rect> scenarioZones,
    required ScoringSystem scoringSystem,
  }) {
    if (_toastTimer > 0) {
      _toastTimer -= dt;
      if (_toastTimer <= 0) instructorToast = null;
    }

    if (isExamFinished || currentQuest == null) return;

    final QuestProgress quest = currentQuest!;
    final Rect? targetZone = scenarioZones[quest.scenario.id];

    // 1. Immediate fail check if live score drops to 40 or below
    if (scoringSystem.score <= 40) {
      _completeCurrentQuest(
        recordedScore: scoringSystem.score,
        failed: true,
        scoringSystem: scoringSystem,
      );
      return;
    }

    // 2. Zone entry & exit detection (finishing the scenario route)
    if (targetZone != null) {
      final bool overlapping = playerCarRect.overlaps(targetZone);
      if (overlapping && !isInActiveZone) {
        isInActiveZone = true;
        _showInstructorMessage('Entered: ${quest.scenario.title}');
      } else if (!overlapping && isInActiveZone) {
        // Player drove all the way through the scenario zone without failing
        isInActiveZone = false;
        _completeCurrentQuest(
          recordedScore: scoringSystem.score,
          failed: false,
          scoringSystem: scoringSystem,
        );
      }
    }
  }

  void _completeCurrentQuest({
    required int recordedScore,
    required bool failed,
    required ScoringSystem scoringSystem,
  }) {
    final QuestProgress quest = activeQuests[currentQuestIndex];
    quest.recordedScore = recordedScore;
    quest.isCompleted = true;
    quest.isFailed = failed;

    if (failed) {
      _showInstructorMessage('Instructor: Failed (${quest.scenario.title})');
    } else {
      _showInstructorMessage('Instructor: Great! Proceed to the next quest.');
    }

    currentQuestIndex++;
    isInActiveZone = false;

    if (currentQuestIndex >= activeQuests.length) {
      // Average all 4 quest scores
      final int sum = activeQuests.fold(
        0,
        (total, q) => total + (q.recordedScore ?? 0),
      );
      finalAverageScore = sum / activeQuests.length;
      isExamFinished = true;
    } else {
      // Reset live score to 100 for the next quest
      scoringSystem.reset();
    }
  }

  void _showInstructorMessage(String msg) {
    instructorToast = msg;
    _toastTimer = 3.5;
  }

  Color _scoreColor(int score) {
    if (score >= 80) return const Color(0xFF69F0AE); // 100–80: Green
    if (score >= 60) return const Color(0xFFFFD54F); // 79–60: Yellow
    return const Color(0xFFFF5252); // <= 60: Red
  }

  /// Renders the TASKS / Score panel on the left side of the screen
  void renderTaskPanel(Canvas canvas, double screenWidth) {
    const double panelX = 24.0;
    const double panelY = 136.0;
    const double panelW = 310.0;

    // Estimate dynamic height based on active description
    const double panelH = 265.0;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(panelX, panelY, panelW, panelH),
        const Radius.circular(12),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.72),
    );

    // Header row: "TASKS" and "Score:"
    _paintText(
      canvas,
      text: 'TASKS',
      offset: const Offset(panelX + 14, panelY + 12),
      style: const TextStyle(
        color: Colors.white,
        fontSize: 13,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.0,
      ),
    );
    _paintText(
      canvas,
      text: 'Score:',
      offset: const Offset(panelX + panelW - 72, panelY + 12),
      style: const TextStyle(
        color: Colors.white70,
        fontSize: 13,
        fontWeight: FontWeight.bold,
      ),
    );

    double cursorY = panelY + 38;

    for (int i = 0; i < activeQuests.length; i++) {
      final QuestProgress q = activeQuests[i];
      final bool isCurrent = (i == currentQuestIndex && !isExamFinished);

      // Quest Title (strikethrough once finished)
      final titlePainter = TextPainter(
        text: TextSpan(
          text: '${i + 1}. ${q.scenario.title}',
          style: TextStyle(
            color: q.isCompleted
                ? Colors.white54
                : (isCurrent ? Colors.white : Colors.white70),
            fontSize: 12.5,
            fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
            decoration: q.isCompleted
                ? TextDecoration.lineThrough
                : TextDecoration.none,
            decorationColor: Colors.white70,
            decorationThickness: 2.0,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 2,
      )..layout(maxWidth: panelW - 95);

      titlePainter.paint(canvas, Offset(panelX + 14, cursorY));

      // Recorded Score beside completed tasks
      if (q.isCompleted && q.recordedScore != null) {
        final int s = q.recordedScore!;
        final String label = (s <= 60 || q.isFailed) ? '$s Failed' : '$s';
        _paintText(
          canvas,
          text: label,
          offset: Offset(panelX + panelW - 72, cursorY),
          style: TextStyle(
            color: _scoreColor(s),
            fontSize: 12.5,
            fontWeight: FontWeight.w900,
          ),
        );
      }
      cursorY += titlePainter.height + 6;
      // Show Description ONLY for the currently active task
      if (isCurrent) {
        _paintText(
          canvas,
          text: 'Description:',
          offset: Offset(panelX + 24, cursorY),
          style: const TextStyle(
            color: Colors.amberAccent,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        );
        cursorY += 15;
        final descPainter = TextPainter(
          text: TextSpan(
            text: q.scenario.description,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              height: 1.25,
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 3,
        )..layout(maxWidth: panelW - 40);
        descPainter.paint(canvas, Offset(panelX + 24, cursorY));
        cursorY += descPainter.height + 10;
      }
    }
    // Instructor Feedback Banner ("Successful" / "Failed")
    if (instructorToast != null) {
      const double toastW = 360;
      final double toastX = (screenWidth - toastW) / 2;
      final bool isBad = instructorToast!.contains('Failed');
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(toastX, 78, toastW, 38),
          const Radius.circular(10),
        ),
        Paint()
          ..color = (isBad ? const Color(0xFFC62828) : const Color(0xFF2E7D32))
              .withValues(alpha: 0.92),
      );
      _paintText(
        canvas,
        text: instructorToast!,
        offset: Offset(toastX + 16, 89),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13.5,
          fontWeight: FontWeight.bold,
        ),
      );
    }
  }

  void _paintText(
    Canvas canvas, {
    required String text,
    required Offset offset,
    required TextStyle style,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }
}
