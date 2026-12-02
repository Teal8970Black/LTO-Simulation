import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../coponents/scoring_system.dart';
import '../game/driving_game.dart';
import '../coponents/scenarios.dart';
import 'database_helper.dart';

class GameScreen extends StatefulWidget {
  final String username;

  const GameScreen({super.key, required this.username});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final Pseudo3DTiledSimulator _game;
  bool _hasSavedCurrentResult = false;
  bool _isPauseDialogOpen = false;

  @override
  void initState() {
    super.initState();
    _game = Pseudo3DTiledSimulator();
  }

  void _clearTouchInputs() {
    _game.drivingSim.playerCar.touchBrake = false;
    _game.drivingSim.playerCar.touchGas = false;
    _game.drivingSim.playerCar.touchLeft = false;
    _game.drivingSim.playerCar.touchRight = false;
  }

  void _backToMainMenu() {
    _clearTouchInputs();
    Navigator.of(context).pop();
  }

  Future<void> _openPauseMenu() async {
    if (_isPauseDialogOpen) return;
    _isPauseDialogOpen = true;
    _clearTouchInputs();
    _game.paused = true;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E2C),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: Colors.amber.withValues(alpha: 0.7),
              width: 2,
            ),
          ),
          title: const Row(
            children: [
              Icon(Icons.pause_circle_filled_rounded, color: Colors.amber),
              SizedBox(width: 10),
              Text(
                'GAME PAUSED',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
            ],
          ),
          content: const Text(
            'Do you want to continue driving or return to the Main Menu?',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: const Text(
                'RESUME',
                style: TextStyle(
                  color: Colors.greenAccent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber,
                foregroundColor: Colors.black,
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _backToMainMenu();
              },
              icon: const Icon(Icons.home_rounded, size: 18),
              label: const Text(
                'BACK TO MAIN MENU',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ],
        );
      },
    );

    if (mounted) {
      _game.paused = false;
      _isPauseDialogOpen = false;
    }
  }

  Future<void> _saveExamAttempt(Pseudo3DTiledSimulator game) async {
    if (_hasSavedCurrentResult) return;
    _hasSavedCurrentResult = true;

    final ScenarioManager manager = game.drivingSim.scenarioManager;
    final scoring = game.drivingSim.scoringSystem;

    final int finalScore = manager.finalAverageScore.round();
    final bool passed = manager.isExamPassed;

    final List<String> violationMessages = scoring.uniqueOverallViolations
        .map((v) => v.message)
        .toList();

    final Map<String, List<ViolationRecord>> violationsByTask =
        scoring.uniqueViolationsByTask;

    final Map<String, int> scenarioScores = {
      for (final q in manager.activeQuests)
        if (q.recordedScore != null) q.scenario.id: q.recordedScore!,
    };

    await DatabaseHelper.instance.saveExamResult(
      username: widget.username,
      score: finalScore,
      passed: passed,
      violations: violationMessages,
      violationsByTask: violationsByTask,
      scenarioScores: scenarioScores,
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final bool isCompactPhone = screenSize.shortestSide < 600;
    final double pauseBtnSize = isCompactPhone ? 38.0 : 44.0;

    return Scaffold(
      body: Stack(
        children: [
          GameWidget<Pseudo3DTiledSimulator>(
            game: _game,
            overlayBuilderMap: {
              'ExamResultOverlay': (context, game) {
                _saveExamAttempt(game);

                final ScenarioManager manager = game.drivingSim.scenarioManager;
                final bool passed = manager.isExamPassed;
                final String avgText = manager.finalAverageScore
                    .toStringAsFixed(1);

                return Container(
                  color: Colors.black.withValues(alpha: 0.78),
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Container(
                        width: isCompactPhone ? 390 : 440,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1E2C),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: passed
                                ? Colors.greenAccent
                                : Colors.redAccent,
                            width: 2.5,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              passed
                                  ? Icons.verified_rounded
                                  : Icons.cancel_rounded,
                              size: 48,
                              color: passed
                                  ? Colors.greenAccent
                                  : Colors.redAccent,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              passed
                                  ? 'CONGRATULATIONS! PASSED'
                                  : 'EXAM FAILED',
                              style: TextStyle(
                                color: passed
                                    ? Colors.greenAccent
                                    : Colors.redAccent,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Final Average Score: $avgText / 100',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ...manager.activeQuests.map((q) {
                              final int s = q.recordedScore ?? 0;
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 3,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        q.scenario.title,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12.5,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      (s <= 60 || q.isFailed)
                                          ? '$s (Failed)'
                                          : '$s',
                                      style: TextStyle(
                                        color: s >= 80
                                            ? Colors.greenAccent
                                            : (s >= 60
                                                  ? Colors.amberAccent
                                                  : Colors.redAccent),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                            const SizedBox(height: 16),
                            if (passed)
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.greenAccent,
                                    foregroundColor: Colors.black,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                  ),
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                  },
                                  child: const Text(
                                    'BACK TO MAIN MENU',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              )
                            else
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.redAccent,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                  ),
                                  onPressed: () {
                                    _hasSavedCurrentResult = false;
                                    game.resetExam();
                                  },
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: const Text(
                                    'REPEAT EXAM (NEW QUESTS)',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            },
          ),

          // Pause button in top-right corner
          Positioned(
            top: 12,
            right: 12,
            child: SafeArea(
              child: Tooltip(
                message: 'Pause Game',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _openPauseMenu,
                    customBorder: const CircleBorder(),
                    child: Ink(
                      width: pauseBtnSize,
                      height: pauseBtnSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            const Color(0xFF1E2638).withValues(alpha: 0.92),
                            const Color(0xFF0E131F).withValues(alpha: 0.94),
                          ],
                        ),
                        border: Border.all(
                          color: Colors.amber.withValues(alpha: 0.7),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.45),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.pause_rounded,
                        color: Colors.amber,
                        size: isCompactPhone ? 20 : 22,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // On-Screen Mobile Driving Controls (portrait & landscape phone viewports)
          if (isCompactPhone) _buildTouchControls(isCompactPhone),
        ],
      ),
    );
  }

  Widget _buildTouchControls(bool isCompactPhone) {
    final double btnSize = isCompactPhone ? 68.0 : 78.0;
    final double gearBtnH = isCompactPhone ? 40.0 : 46.0;

    return Positioned.fill(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // LEFT SIDE: BRAKE & GAS
              Row(
                children: [
                  _holdButton(
                    width: btnSize,
                    height: btnSize,
                    label: 'BRAKE',
                    icon: Icons.south_rounded,
                    color: Colors.redAccent,
                    onChanged: (pressed) {
                      _game.drivingSim.playerCar.touchBrake = pressed;
                    },
                  ),
                  const SizedBox(width: 12),
                  _holdButton(
                    width: btnSize,
                    height: btnSize,
                    label: 'GAS',
                    icon: Icons.north_rounded,
                    color: Colors.greenAccent,
                    onChanged: (pressed) {
                      _game.drivingSim.playerCar.touchGas = pressed;
                    },
                  ),
                ],
              ),
              // RIGHT SIDE: GEAR SHIFT UP & DOWN on top, LEFT & RIGHT below
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    children: [
                      _tapButton(
                        width: btnSize,
                        height: gearBtnH,
                        label: 'GEAR ▼',
                        color: Colors.amber,
                        onTap: () => _game.drivingSim.playerCar.shiftGearDown(),
                      ),
                      const SizedBox(width: 12),
                      _tapButton(
                        width: btnSize,
                        height: gearBtnH,
                        label: 'GEAR ▲',
                        color: Colors.lightBlueAccent,
                        onTap: () => _game.drivingSim.playerCar.shiftGearUp(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _holdButton(
                        width: btnSize,
                        height: btnSize,
                        label: 'LEFT',
                        icon: Icons.turn_left_rounded,
                        color: Colors.white,
                        onChanged: (pressed) {
                          _game.drivingSim.playerCar.touchLeft = pressed;
                        },
                      ),
                      const SizedBox(width: 12),
                      _holdButton(
                        width: btnSize,
                        height: btnSize,
                        label: 'RIGHT',
                        icon: Icons.turn_right_rounded,
                        color: Colors.white,
                        onChanged: (pressed) {
                          _game.drivingSim.playerCar.touchRight = pressed;
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _holdButton({
    required double width,
    required double height,
    required String label,
    required IconData icon,
    required Color color,
    required ValueChanged<bool> onChanged,
  }) {
    return Listener(
      onPointerDown: (_) => onChanged(true),
      onPointerUp: (_) => onChanged(false),
      onPointerCancel: (_) => onChanged(false),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.8), width: 2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tapButton({
    required double width,
    required double height,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.8), width: 1.5),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}
